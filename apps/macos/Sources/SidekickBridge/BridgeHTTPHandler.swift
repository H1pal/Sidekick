import Foundation
import NIOCore
import NIOHTTP1

/// All mutable fields are confined to this channel's event loop.
final class BridgeHTTPHandler: ChannelInboundHandler {
  typealias InboundIn = HTTPServerRequestPart
  typealias OutboundOut = HTTPServerResponsePart
  private static let bodyLimit = 64 * 1024
  private let admission: RequestAdmission
  private let instanceID: UUID
  private let appVersion: String
  private var head: HTTPRequestHead?
  private var body = Data()
  private var oversized = false
  private var authorized = false
  private var ended = false
  private var responding = false
  private var authentication: Task<Void, Never>?

  init(admission: RequestAdmission, instanceID: UUID, appVersion: String) {
    self.admission = admission
    self.instanceID = instanceID
    self.appVersion = appVersion
  }

  func channelRead(context: ChannelHandlerContext, data: NIOAny) {
    guard !responding else { return }
    switch unwrapInboundIn(data) {
    case .head(let head):
      guard self.head == nil else {
        fail(.badRequest, "INVALID_REQUEST", context)
        return
      }
      self.head = head
      // Stop further reads while the vault authorizes; already decoded body parts stay bounded below.
      let channel = context.channel
      channel.setOption(ChannelOptions.autoRead, value: false).whenFailure { _ in
        channel.close(promise: nil)
      }
      let authorization = head.headers["authorization"]
      let value = authorization.count == 1 ? authorization[0] : nil
      let bound = NIOLoopBound((self, context), eventLoop: context.eventLoop)
      let loop = context.eventLoop
      let admission = self.admission
      authentication = Task {
        let result = await admission.admit(authorization: value)
        loop.execute {
          let (handler, context) = bound.value
          guard context.channel.isActive, !handler.responding else { return }
          handler.didAuthenticate(result, context: context)
        }
      }
    case .body(var buffer):
      guard body.count + buffer.readableBytes <= Self.bodyLimit else {
        oversized = true
        if authorized { fail(.payloadTooLarge, "BODY_TOO_LARGE", context) }
        return
      }
      body.append(contentsOf: buffer.readBytes(length: buffer.readableBytes) ?? [])
    case .end:
      ended = true
      if authorized { finish(context) }
    }
  }

  private func didAuthenticate(_ result: Admission, context: ChannelHandlerContext) {
    switch result {
    case .unauthorized:
      fail(.unauthorized, "UNAUTHORIZED", context)
      return
    case .limited:
      fail(.tooManyRequests, "RATE_LIMITED", context, retryAfter: true)
      return
    case .unavailable:
      fail(.internalServerError, "INTERNAL_ERROR", context)
      return
    case .allowed: break
    }
    guard let head else { return }
    let expectedHost = "127.0.0.1:\(context.channel.localAddress?.port ?? 0)"
    guard head.headers["host"] == [expectedHost], !head.headers.contains(name: "origin"),
      head.method != .OPTIONS
    else {
      fail(.forbidden, "FORBIDDEN", context)
      return
    }
    if oversized
      || head.headers.first(name: "content-length").flatMap(Int.init).map({ $0 > Self.bodyLimit })
        == true
    {
      fail(.payloadTooLarge, "BODY_TOO_LARGE", context)
      return
    }
    authorized = true
    if ended {
      finish(context)
    } else {
      let channel = context.channel
      channel.setOption(ChannelOptions.autoRead, value: true).whenFailure { _ in
        channel.close(promise: nil)
      }
    }
  }

  private func finish(_ context: ChannelHandlerContext) {
    guard let head else { return }
    if !body.isEmpty {
      do { _ = try JSONSerialization.jsonObject(with: body, options: [.fragmentsAllowed]) } catch {
        fail(.badRequest, "INVALID_JSON", context)
        return
      }
      // This slice has no body-bearing endpoints yet; any JSON is a schema violation.
      fail(.unprocessableEntity, "SCHEMA_VIOLATION", context)
      return
    }
    guard head.method == .GET, head.uri == "/v1/health" else {
      fail(.notFound, "NOT_FOUND", context)
      return
    }
    send(
      .ok,
      object: [
        "protocol_version": 1, "server_instance_id": instanceID.uuidString,
        "app_version": appVersion,
      ], context: context)
  }

  private func fail(
    _ status: HTTPResponseStatus, _ code: String, _ context: ChannelHandlerContext,
    retryAfter: Bool = false
  ) {
    send(
      status, object: ["error": ["code": code, "message": code, "request_id": UUID().uuidString]],
      context: context, retryAfter: retryAfter)
  }

  private func send(
    _ status: HTTPResponseStatus, object: [String: Any], context: ChannelHandlerContext,
    retryAfter: Bool = false
  ) {
    guard !responding else { return }
    responding = true
    let data =
      (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])) ?? Data()
    var headers = HTTPHeaders([
      ("Content-Type", "application/json"), ("Content-Length", String(data.count)),
      ("Connection", "close"), ("Cache-Control", "no-store"),
    ])
    if retryAfter { headers.add(name: "Retry-After", value: "1") }
    context.write(
      wrapOutboundOut(.head(HTTPResponseHead(version: .http1_1, status: status, headers: headers))),
      promise: nil)
    var buffer = context.channel.allocator.buffer(capacity: data.count)
    buffer.writeBytes(data)
    context.write(wrapOutboundOut(.body(.byteBuffer(buffer))), promise: nil)
    let promise = context.eventLoop.makePromise(of: Void.self)
    context.writeAndFlush(wrapOutboundOut(.end(nil)), promise: promise)
    // Closing after the flush is essential: unread oversized bodies cannot become another request.
    let channel = context.channel
    promise.futureResult.whenComplete { _ in channel.close(promise: nil) }
  }

  func channelInactive(context: ChannelHandlerContext) {
    authentication?.cancel()
    context.fireChannelInactive()
  }
  func errorCaught(context: ChannelHandlerContext, error: Error) {
    fail(.badRequest, "INVALID_REQUEST", context)
  }
}

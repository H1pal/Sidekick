import Foundation
import NIOCore
import NIOHTTP1

/// All mutable fields are confined to this channel's event loop.
final class BridgeHTTPHandler: ChannelInboundHandler {
  typealias InboundIn = HTTPServerRequestPart
  typealias OutboundOut = HTTPServerResponsePart
  private static let bodyLimit = 64 * 1024
  private let admission: RequestAdmission
  private let store: SessionStore
  private var head: HTTPRequestHead?
  private var body = Data()
  private var oversized = false
  private var connectorID: UUID?
  private var authorized: Bool { connectorID != nil }
  private var routing = false
  private var route: Task<Void, Never>?
  private var ended = false
  private var responding = false
  private var authentication: Task<Void, Never>?

  init(admission: RequestAdmission, store: SessionStore) {
    self.admission = admission
    self.store = store
  }

  func channelRead(context: ChannelHandlerContext, data: NIOAny) {
    guard !responding, !routing else { return }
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
    case .allowed(let connectorID): self.connectorID = connectorID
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
    guard let head, let connectorID, !routing else { return }
    routing = true
    let request = BridgeAPIRequest(
      connectorID: connectorID, method: head.method.rawValue, path: head.uri,
      idempotencyKeys: head.headers["idempotency-key"], contentTypes: head.headers["content-type"],
      body: body)
    let bound = NIOLoopBound((self, context), eventLoop: context.eventLoop)
    let loop = context.eventLoop
    let store = self.store
    route = Task {
      guard !Task.isCancelled else { return }
      let response = await store.respond(to: request)
      guard !Task.isCancelled else { return }
      loop.execute {
        let (handler, context) = bound.value
        guard context.channel.isActive, !handler.responding else { return }
        handler.send(
          HTTPResponseStatus(statusCode: response.status), data: response.body, context: context)
      }
    }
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
    let data =
      (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])) ?? Data()
    send(status, data: data, context: context, retryAfter: retryAfter)
  }

  private func send(
    _ status: HTTPResponseStatus, data: Data, context: ChannelHandlerContext,
    retryAfter: Bool = false
  ) {
    guard !responding else { return }
    responding = true
    var headers = HTTPHeaders([("Connection", "close"), ("Cache-Control", "no-store")])
    if status != .noContent {
      headers.add(name: "Content-Type", value: "application/json")
      headers.add(name: "Content-Length", value: String(data.count))
    }
    if status == .unauthorized { headers.add(name: "WWW-Authenticate", value: "Bearer") }
    if retryAfter { headers.add(name: "Retry-After", value: "1") }
    context.write(
      wrapOutboundOut(.head(HTTPResponseHead(version: .http1_1, status: status, headers: headers))),
      promise: nil)
    if status != .noContent {
      var buffer = context.channel.allocator.buffer(capacity: data.count)
      buffer.writeBytes(data)
      context.write(wrapOutboundOut(.body(.byteBuffer(buffer))), promise: nil)
    }
    let promise = context.eventLoop.makePromise(of: Void.self)
    context.writeAndFlush(wrapOutboundOut(.end(nil)), promise: promise)
    // Closing after the flush is essential: unread oversized bodies cannot become another request.
    let channel = context.channel
    promise.futureResult.whenComplete { _ in channel.close(promise: nil) }
  }

  func channelInactive(context: ChannelHandlerContext) {
    authentication?.cancel()
    route?.cancel()
    context.fireChannelInactive()
  }
  func errorCaught(context: ChannelHandlerContext, error: Error) {
    fail(.badRequest, "INVALID_REQUEST", context)
  }
}

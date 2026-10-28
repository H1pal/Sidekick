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
  private let limits: BridgeRequestLimits
  private let connections: NIOLoopBound<BridgeConnectionBudget>
  private let workBudget: BridgeWorkBudget
  private let acceptedAt: NIODeadline
  private let beforeResponse: (@Sendable () async -> Void)?
  private var workLease: BridgeWorkLease?
  private var closed = false
  private var deadlinesStarted = false
  private enum Deadline: Hashable { case header, body, overall }
  private var deadlines: [Deadline: Scheduled<Void>] = [:]

  init(
    admission: RequestAdmission, store: SessionStore, limits: BridgeRequestLimits,
    connections: NIOLoopBound<BridgeConnectionBudget>, workBudget: BridgeWorkBudget,
    acceptedAt: NIODeadline, beforeResponse: (@Sendable () async -> Void)?
  ) {
    self.admission = admission
    self.store = store
    self.limits = limits
    self.connections = connections
    self.workBudget = workBudget
    self.acceptedAt = acceptedAt
    self.beforeResponse = beforeResponse
  }

  func handlerAdded(context: ChannelHandlerContext) {
    if context.channel.isActive { startDeadlines(context) }
  }
  func channelActive(context: ChannelHandlerContext) {
    startDeadlines(context)
    context.fireChannelActive()
  }
  private func startDeadlines(_ context: ChannelHandlerContext) {
    guard !deadlinesStarted, !closed else { return }
    deadlinesStarted = true
    arm(.header, at: acceptedAt + limits.headerTimeout, context: context)
    arm(.overall, at: acceptedAt + limits.overallTimeout, context: context)
  }
  private func arm(_ deadline: Deadline, at time: NIODeadline, context: ChannelHandlerContext) {
    guard deadlines[deadline] == nil, !closed else { return }
    let bound = NIOLoopBound((self, context), eventLoop: context.eventLoop)
    connections.value.deadlineAdded()
    deadlines[deadline] = context.eventLoop.scheduleTask(deadline: time) {
      let (handler, context) = bound.value
      guard handler.deadlines.removeValue(forKey: deadline) != nil else { return }
      handler.connections.value.deadlineRemoved()
      guard !handler.closed else { return }
      handler.closeForLimit(context)
    }
  }
  private func cancel(_ deadline: Deadline) {
    guard let scheduled = deadlines.removeValue(forKey: deadline) else { return }
    connections.value.deadlineRemoved()
    scheduled.cancel()
  }
  private func cleanUp() {
    closed = true
    for deadline in Array(deadlines.keys) { cancel(deadline) }
    authentication?.cancel()
    route?.cancel()
    authentication = nil
    route = nil
    // A task still awaiting a non-cooperative dependency retains its own lease.
    workLease = nil
  }
  private func closeForLimit(_ context: ChannelHandlerContext) {
    guard !closed else { return }
    cleanUp()
    context.close(promise: nil)
  }

  func channelRead(context: ChannelHandlerContext, data: NIOAny) {
    guard !closed, !responding, !routing else { return }
    switch unwrapInboundIn(data) {
    case .head(let head):
      guard self.head == nil else {
        fail(.badRequest, "INVALID_REQUEST", context)
        return
      }
      self.head = head
      cancel(.header)
      guard let lease = workBudget.acquire() else {
        closeForLimit(context)
        return
      }
      workLease = lease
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
        defer { withExtendedLifetime(lease) {} }
        guard !Task.isCancelled else { return }
        let result = await admission.admit(authorization: value)
        guard !Task.isCancelled, channel.isActive else { return }
        loop.execute {
          let (handler, context) = bound.value
          guard context.channel.isActive, !handler.closed, !handler.responding else { return }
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
      cancel(.body)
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
      arm(.body, at: .now() + limits.bodyTimeout, context: context)
      let channel = context.channel
      channel.setOption(ChannelOptions.autoRead, value: true).whenFailure { _ in
        channel.close(promise: nil)
      }
    }
  }

  private func finish(_ context: ChannelHandlerContext) {
    guard let head, let connectorID, let lease = workLease, !closed, !routing else { return }
    routing = true
    let request = BridgeAPIRequest(
      connectorID: connectorID, method: head.method.rawValue, path: head.uri,
      idempotencyKeys: head.headers["idempotency-key"], contentTypes: head.headers["content-type"],
      body: body)
    let bound = NIOLoopBound((self, context), eventLoop: context.eventLoop)
    let loop = context.eventLoop
    let store = self.store
    let channel = context.channel
    let beforeResponse = self.beforeResponse
    route = Task {
      defer { withExtendedLifetime(lease) {} }
      guard !Task.isCancelled else { return }
      if let beforeResponse { await beforeResponse() }
      guard !Task.isCancelled, channel.isActive else { return }
      let response = await store.respond(to: request)
      guard !Task.isCancelled, channel.isActive else { return }
      loop.execute {
        let (handler, context) = bound.value
        guard context.channel.isActive, !handler.closed, !handler.responding else { return }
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
    guard !closed, !responding else { return }
    responding = true
    cancel(.header)
    cancel(.body)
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
    cleanUp()
    context.fireChannelInactive()
  }
  func handlerRemoved(context: ChannelHandlerContext) { cleanUp() }
  func errorCaught(context: ChannelHandlerContext, error: Error) {
    fail(.badRequest, "INVALID_REQUEST", context)
  }
}

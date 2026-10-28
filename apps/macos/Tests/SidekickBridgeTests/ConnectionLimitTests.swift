import Darwin
import Foundation
import NIOCore
import NIOPosix
import Testing

@testable import SidekickBridge

struct ConnectionLimitTests {
  @Test func incompleteHeaderCannotOccupyTheServerIndefinitely() async throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let bridge = LoopbackBridge(
      appVersion: "limits-test", discoveryDirectory: directory,
      vault: InMemoryTokenVault())
    let endpoint = try await bridge.start()
    let socket = try limitSocket(port: endpoint.port)
    defer { close(socket) }
    try limitSend(socket, "GET /v1/health HTTP/1.1\r\nHo")
    let result = try await limitReceive(socket, timeout: 6)
    #expect(
      result.closed, "An incomplete header must close after the finite production header deadline")
    #expect(result.response.isEmpty)
    try await bridge.stop()
  }
  @Test func authenticatedIncompleteBodyHasAFiniteAbsoluteDeadline() async throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let bridge = LoopbackBridge(
      appVersion: "limits-test", discoveryDirectory: directory,
      vault: InMemoryTokenVault())
    let credential = try await bridge.createConnection()
    let endpoint = try await bridge.start()
    let socket = try limitSocket(port: endpoint.port)
    defer { close(socket) }
    try limitSend(
      socket,
      "POST /v1/sessions HTTP/1.1\r\nHost: 127.0.0.1:\(endpoint.port)\r\nAuthorization: Bearer \(credential.token)\r\nContent-Length: 20\r\n\r\nx"
    )
    let result = try await limitReceive(socket, timeout: 6)
    #expect(result.closed, "An authenticated unfinished body must have a finite deadline")
    #expect(result.response.isEmpty)
    try await bridge.stop()
  }

  @Test func fullConnectionCapacityClosesAnAdditionalSocketWithoutAnHTTPResponse() async throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let bridge = LoopbackBridge(
      appVersion: "limits-test", discoveryDirectory: directory,
      vault: InMemoryTokenVault())
    let endpoint = try await bridge.start()
    var held: [Int32] = []
    defer { for socket in held { close(socket) } }
    for _ in 0..<32 {
      let socket = try limitSocket(port: endpoint.port)
      held.append(socket)
      try limitSend(socket, "GET /v1/health HTTP/1.1\r\nHo")
    }
    let excess = try limitSocket(port: endpoint.port)
    defer { close(excess) }
    let result = try await limitReceive(excess, timeout: 0.5)
    #expect(result.closed, "The accepted socket cap must prevent another idle connection")
    #expect(result.response.isEmpty)
    try await bridge.stop()
  }

}

private func limitSocket(port: UInt16) throws -> Int32 {
  let fd = socket(AF_INET, SOCK_STREAM, 0)
  guard fd >= 0 else { throw SocketTestError.system(errno) }
  var noSignal: Int32 = 1
  var timeout = timeval(tv_sec: 2, tv_usec: 0)
  setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &noSignal, socklen_t(MemoryLayout<Int32>.size))
  setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
  var address = sockaddr_in()
  address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
  address.sin_family = sa_family_t(AF_INET)
  address.sin_port = port.bigEndian
  inet_pton(AF_INET, "127.0.0.1", &address.sin_addr)
  let status = withUnsafePointer(to: &address) { pointer in
    pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
      connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
    }
  }
  guard status == 0 else {
    close(fd)
    throw SocketTestError.system(errno)
  }
  return fd
}

private func limitSend(_ fd: Int32, _ text: String) throws {
  try Array(text.utf8).withUnsafeBytes { bytes in
    var offset = 0
    while offset < bytes.count {
      let sent = send(fd, bytes.baseAddress!.advanced(by: offset), bytes.count - offset, 0)
      guard sent > 0 else { throw SocketTestError.system(errno) }
      offset += sent
    }
  }
}

private func limitReceive(_ fd: Int32, timeout: TimeInterval) async throws -> (
  response: String, closed: Bool
) {
  try await withCheckedThrowingContinuation { continuation in
    DispatchQueue.global(qos: .userInitiated).async {
      continuation.resume(with: Result { try blockingLimitReceive(fd, timeout: timeout) })
    }
  }
}

private func blockingLimitReceive(_ fd: Int32, timeout: TimeInterval) throws -> (
  response: String, closed: Bool
) {
  let deadline = ProcessInfo.processInfo.systemUptime + timeout
  var body = Data()
  var bytes = [UInt8](repeating: 0, count: 4096)
  while ProcessInfo.processInfo.systemUptime < deadline, body.count < 100_000 {
    var descriptor = pollfd(fd: fd, events: Int16(POLLIN | POLLHUP | POLLERR), revents: 0)
    let available = poll(&descriptor, 1, 50)
    if available == 0 { continue }
    if available < 0 {
      if errno == EINTR { continue }
      throw SocketTestError.system(errno)
    }
    let count = recv(fd, &bytes, bytes.count, 0)
    if count == 0 { return (String(decoding: body, as: UTF8.self), true) }
    if count < 0 {
      if errno == ECONNRESET { return (String(decoding: body, as: UTF8.self), true) }
      throw SocketTestError.system(errno)
    }
    body.append(contentsOf: bytes.prefix(count))
  }
  return (String(decoding: body, as: UTF8.self), false)
}

extension ConnectionLimitTests {
  @Test func headerDeadlineIsAbsoluteEvenWhileBytesKeepArriving() async throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let bridge = LoopbackBridge(
      appVersion: "limits-test", discoveryDirectory: directory,
      vault: InMemoryTokenVault(),
      limits: BridgeRequestLimits(
        headerTimeout: .milliseconds(500),
        bodyTimeout: .seconds(2), overallTimeout: .seconds(3)))
    let endpoint = try await bridge.start()
    let socket = try limitSocket(port: endpoint.port)
    defer { close(socket) }
    try limitSend(socket, "G")
    let dripStartedAt = ContinuousClock.now
    let sender = Task.detached {
      var sent = 0
      var firstSendElapsed: Duration?
      for byte in "ET /v1/health HTTP/1.1\r\nHost: 127.0.0.1" {
        do {
          try await Task.sleep(for: .milliseconds(50))
          try Task.checkCancellation()
        } catch { break }
        do {
          try limitSend(socket, String(byte))
          sent += 1
          if firstSendElapsed == nil { firstSendElapsed = dripStartedAt.duration(to: .now) }
        } catch { break }
      }
      return (sent: sent, firstSendElapsed: firstSendElapsed)
    }
    let result = try await limitReceive(socket, timeout: 1.5)
    sender.cancel()
    let drip = await sender.value
    print(
      "header drip diagnostics: firstSendElapsed=\(String(describing: drip.firstSendElapsed)) sent=\(drip.sent) elapsed=\(dripStartedAt.duration(to: .now))"
    )
    #expect(drip.sent >= 2)
    #expect(result.closed)
    #expect(result.response.isEmpty)
    #expect(await waitForUsage(bridge) { $0.connections == 0 && $0.scheduledDeadlines == 0 })
    try await bridge.stop()
  }

  @Test func bodyDeadlineIsAbsoluteEvenWhileChunksKeepArriving() async throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let bridge = LoopbackBridge(
      appVersion: "limits-test", discoveryDirectory: directory,
      vault: InMemoryTokenVault(),
      limits: BridgeRequestLimits(
        headerTimeout: .seconds(2),
        bodyTimeout: .milliseconds(500), overallTimeout: .seconds(3)))
    let credential = try await bridge.createConnection()
    let endpoint = try await bridge.start()
    let socket = try limitSocket(port: endpoint.port)
    defer { close(socket) }
    try limitSend(
      socket,
      "POST /v1/sessions HTTP/1.1\r\nHost: 127.0.0.1:\(endpoint.port)\r\nAuthorization: Bearer \(credential.token)\r\nTransfer-Encoding: chunked\r\n\r\n1\r\nx\r\n"
    )
    let dripStartedAt = ContinuousClock.now
    let sender = Task.detached {
      var sent = 0
      var firstSendElapsed: Duration?
      for _ in 0..<40 {
        do {
          try await Task.sleep(for: .milliseconds(50))
          try Task.checkCancellation()
        } catch { break }
        do {
          try limitSend(socket, "1\r\nx\r\n")
          sent += 1
          if firstSendElapsed == nil { firstSendElapsed = dripStartedAt.duration(to: .now) }
        } catch { break }
      }
      return (sent: sent, firstSendElapsed: firstSendElapsed)
    }
    let result = try await limitReceive(socket, timeout: 1.5)
    sender.cancel()
    let drip = await sender.value
    print(
      "body drip diagnostics: firstSendElapsed=\(String(describing: drip.firstSendElapsed)) sent=\(drip.sent) elapsed=\(dripStartedAt.duration(to: .now))"
    )
    #expect(drip.sent >= 2)
    #expect(result.closed)
    #expect(result.response.isEmpty)
    #expect(
      await waitForUsage(bridge) {
        $0.connections == 0 && $0.scheduledDeadlines == 0 && $0.outstandingWork == 0
      })
    try await bridge.stop()
  }

  @Test func socketCapacityRecoversAfterPeerCloseDeadlineAndRestartWithoutTimerLeaks() async throws
  {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    // Observe admission/peer-close separately from short deadline expiry. A 250ms
    // lifetime can expire before a busy executor observes an accepted socket.
    let bridge = LoopbackBridge(
      appVersion: "limits-test", discoveryDirectory: directory,
      vault: InMemoryTokenVault(),
      limits: BridgeRequestLimits(
        maximumConnections: 1,
        headerTimeout: .seconds(10), bodyTimeout: .seconds(10),
        overallTimeout: .seconds(20)))
    let credential = try await bridge.createConnection()
    let endpoint = try await bridge.start()
    let first = try limitSocket(port: endpoint.port)
    #expect(await waitForUsage(bridge) { $0.connections == 1 && $0.scheduledDeadlines == 2 })
    let excess = try limitSocket(port: endpoint.port)
    #expect(try await limitReceive(excess, timeout: 1).closed)
    close(excess)
    close(first)
    #expect(await waitForUsage(bridge) { $0.connections == 0 && $0.scheduledDeadlines == 0 })
    #expect(try await request(endpoint, token: credential.token).1.statusCode == 200)
    try await bridge.stop()

    let deadlineBridge = LoopbackBridge(
      appVersion: "limits-test", discoveryDirectory: directory,
      vault: InMemoryTokenVault(),
      limits: BridgeRequestLimits(
        maximumConnections: 1,
        headerTimeout: .milliseconds(250), bodyTimeout: .milliseconds(250),
        overallTimeout: .seconds(2)))
    let deadlineCredential = try await deadlineBridge.createConnection()
    let deadlineEndpoint = try await deadlineBridge.start()
    let partial = try limitSocket(port: deadlineEndpoint.port)
    defer { close(partial) }
    try limitSend(partial, "GET /v1/health HTTP/1.1\r\nH")
    #expect(try await limitReceive(partial, timeout: 1).closed)
    #expect(
      await waitForUsage(deadlineBridge) { $0.connections == 0 && $0.scheduledDeadlines == 0 })
    #expect(
      try await request(deadlineEndpoint, token: deadlineCredential.token).1.statusCode == 200)
    try await deadlineBridge.stop()
    let stopped = await deadlineBridge.resourceUsage()
    #expect(
      stopped.connections == 0 && stopped.scheduledDeadlines == 0 && stopped.outstandingWork == 0)
    let restarted = try await deadlineBridge.start()
    #expect(restarted.serverInstanceID != deadlineEndpoint.serverInstanceID)
    #expect(try await request(restarted, token: deadlineCredential.token).1.statusCode == 200)
    #expect(
      await waitForUsage(deadlineBridge) {
        $0.connections == 0 && $0.scheduledDeadlines == 0 && $0.outstandingWork == 0
      })
    try await deadlineBridge.stop()
  }

  @Test func overallDeadlineBoundsStalledAuthAndWorkRemainsCappedAcrossRestart() async throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let gate = LimitWorkGate()
    let vault = DelayedLimitVault(gate: gate)
    let bridge = LoopbackBridge(
      appVersion: "limits-test", discoveryDirectory: directory,
      vault: vault,
      limits: BridgeRequestLimits(
        maximumConnections: 2, maximumConcurrentWork: 1,
        headerTimeout: .seconds(2), bodyTimeout: .seconds(2), overallTimeout: .milliseconds(250)))
    let credential = try await bridge.createConnection()
    let endpoint = try await bridge.start()
    let first = try limitSocket(port: endpoint.port)
    defer { close(first) }
    try limitSend(first, healthRequest(endpoint, credential))
    #expect(await waitForUsage(bridge) { $0.outstandingWork == 1 })
    let expired = try await limitReceive(first, timeout: 1.5)
    #expect(expired.closed && expired.response.isEmpty)
    #expect(
      await waitForUsage(bridge) {
        $0.connections == 0 && $0.scheduledDeadlines == 0 && $0.outstandingWork == 1
      })
    let excess = try limitSocket(port: endpoint.port)
    try limitSend(excess, healthRequest(endpoint, credential))
    let denied = try await limitReceive(excess, timeout: 1)
    close(excess)
    #expect(denied.closed && denied.response.isEmpty)
    #expect(await vault.lookups == 1)
    try await bridge.stop()
    #expect(await bridge.resourceUsage().outstandingWork == 1)
    let restarted = try await bridge.start()
    let afterRestart = try limitSocket(port: restarted.port)
    try limitSend(afterRestart, healthRequest(restarted, credential))
    let stillCapped = try await limitReceive(afterRestart, timeout: 1)
    close(afterRestart)
    #expect(stillCapped.closed && stillCapped.response.isEmpty)
    #expect(await vault.lookups == 1)
    await gate.release()
    #expect(await waitForUsage(bridge) { $0.outstandingWork == 0 })
    #expect(try await request(restarted, token: credential.token).1.statusCode == 200)
    #expect(
      await waitForUsage(bridge) {
        $0.connections == 0 && $0.scheduledDeadlines == 0 && $0.outstandingWork == 0
      })
    try await bridge.stop()
  }

  @Test func overallDeadlineCancelsALateRouteWithoutRetainingItsSocketOrTimers() async throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let gate = LimitWorkGate()
    let bridge = LoopbackBridge(
      appVersion: "limits-test", discoveryDirectory: directory,
      vault: InMemoryTokenVault(),
      limits: BridgeRequestLimits(
        maximumConcurrentWork: 1,
        headerTimeout: .seconds(2), bodyTimeout: .seconds(2), overallTimeout: .milliseconds(250)),
      beforeResponse: { await gate.wait() })
    let credential = try await bridge.createConnection()
    let endpoint = try await bridge.start()
    let socket = try limitSocket(port: endpoint.port)
    defer { close(socket) }
    try limitSend(socket, healthRequest(endpoint, credential))
    #expect(await gate.waitForEntry())
    let timedOut = try await limitReceive(socket, timeout: 1.5)
    #expect(timedOut.closed && timedOut.response.isEmpty)
    #expect(
      await waitForUsage(bridge) {
        $0.connections == 0 && $0.scheduledDeadlines == 0 && $0.outstandingWork == 1
      })
    try await bridge.stop()
    #expect(await bridge.resourceUsage().outstandingWork == 1)
    let restarted = try await bridge.start()
    let excess = try limitSocket(port: restarted.port)
    try limitSend(excess, healthRequest(restarted, credential))
    let stillCapped = try await limitReceive(excess, timeout: 1)
    close(excess)
    #expect(stillCapped.closed && stillCapped.response.isEmpty)
    #expect(await gate.entryCount == 1)
    await gate.release()
    #expect(await waitForUsage(bridge) { $0.outstandingWork == 0 })
    #expect(try await request(restarted, token: credential.token).1.statusCode == 200)
    #expect(
      await waitForUsage(bridge) {
        $0.connections == 0 && $0.scheduledDeadlines == 0 && $0.outstandingWork == 0
      })
    try await bridge.stop()
  }

  @Test func initializerFailureReturnsTheConnectionSlotBeforeTheNextAccept() async throws {
    let group = MultiThreadedEventLoopGroup(numberOfThreads: 1)
    let eventLoop = group.next()
    let budget = try await eventLoop.submit {
      NIOLoopBound(BridgeConnectionBudget(maximum: 1, eventLoop: eventLoop), eventLoop: eventLoop)
    }.get()
    let server = try await ServerBootstrap(group: group)
      .childChannelInitializer { channel in
        guard budget.value.acquire(channel) else {
          channel.close(promise: nil)
          return channel.eventLoop.makeSucceededFuture(())
        }
        // Exercise NIO Bootstrap's real initializer-failure/closeFuture path.
        return channel.eventLoop.makeFailedFuture(SyntheticPipelineFailure())
      }.bind(host: "127.0.0.1", port: 0).get()
    do {
      let port = try #require(server.localAddress?.port.flatMap(UInt16.init(exactly:)))
      for _ in 0..<2 {
        let socket = try limitSocket(port: port)
        let result = try await limitReceive(socket, timeout: 1)
        close(socket)
        #expect(result.closed && result.response.isEmpty)
        #expect(try await eventLoop.submit { budget.value.activeCount }.get() == 0)
      }
    } catch {
      try? await server.close().get()
      try? await group.shutdownGracefully()
      throw error
    }
    try await server.close().get()
    try await group.shutdownGracefully()
  }

  @Test func completeAuthenticatedRequestMayWaitForARouteBeyondHeaderAndBodyDeadlines() async throws
  {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let bridge = LoopbackBridge(
      appVersion: "limits-test", discoveryDirectory: directory,
      vault: InMemoryTokenVault(),
      limits: BridgeRequestLimits(
        headerTimeout: .milliseconds(100),
        bodyTimeout: .milliseconds(100), overallTimeout: .seconds(2)),
      beforeResponse: { try? await Task.sleep(for: .milliseconds(300)) })
    let credential = try await bridge.createConnection()
    let endpoint = try await bridge.start()
    #expect(try await request(endpoint, token: credential.token).1.statusCode == 200)
    #expect(
      await waitForUsage(bridge) {
        $0.connections == 0 && $0.scheduledDeadlines == 0 && $0.outstandingWork == 0
      })
    try await bridge.stop()
  }
}

private func healthRequest(_ endpoint: BridgeEndpoint, _ credential: ConnectionCredential) -> String
{
  "GET /v1/health HTTP/1.1\r\nHost: 127.0.0.1:\(endpoint.port)\r\nAuthorization: Bearer \(credential.token)\r\n\r\n"
}

private func waitForUsage(
  _ bridge: LoopbackBridge,
  _ predicate: @Sendable (BridgeResourceUsage) -> Bool
) async -> Bool {
  let deadline = ContinuousClock.now.advanced(by: .seconds(2))
  while ContinuousClock.now < deadline {
    if predicate(await bridge.resourceUsage()) { return true }
    try? await Task.sleep(for: .milliseconds(5))
  }
  return false
}

private actor LimitWorkGate {
  private var open = false
  private(set) var entryCount = 0
  private var continuations: [CheckedContinuation<Void, Never>] = []
  func wait() async {
    entryCount += 1
    if !open { await withCheckedContinuation { continuations.append($0) } }
  }
  func waitForEntry() async -> Bool {
    let deadline = ContinuousClock.now.advanced(by: .seconds(2))
    while entryCount == 0, ContinuousClock.now < deadline {
      try? await Task.sleep(for: .milliseconds(5))
    }
    return entryCount > 0
  }
  func release() {
    open = true
    let pending = continuations
    continuations.removeAll()
    for continuation in pending { continuation.resume() }
  }
}

private actor DelayedLimitVault: TokenVault {
  private let gate: LimitWorkGate
  private var connectorID: UUID?
  private(set) var lookups = 0
  init(gate: LimitWorkGate) { self.gate = gate }
  func insert(token: Data, connectorID: UUID) { self.connectorID = connectorID }
  func authenticate(token: Data) async -> UUID? {
    lookups += 1
    await gate.wait()
    return connectorID
  }
  func revoke(connectorID: UUID) { self.connectorID = nil }
  func connections() -> [ConnectionMetadata] { [] }
}

private struct SyntheticPipelineFailure: Error {}

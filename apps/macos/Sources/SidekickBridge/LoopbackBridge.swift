import Foundation
import NIOCore
import NIOHTTP1
import NIOPosix

/// The application owns startup, shutdown and explicit credential presentation.
public actor LoopbackBridge {
  private let appVersion: String
  private let discovery: EndpointDiscovery
  private let admission: RequestAdmission
  private let now: @Sendable () -> TimeInterval
  private var sessionStore: SessionStore?
  private var channel: Channel?
  private var group: MultiThreadedEventLoopGroup?
  private var endpoint: BridgeEndpoint?
  private var transitioning = false
  private let limits: BridgeRequestLimits
  private let workBudget: BridgeWorkBudget
  private let beforeResponse: (@Sendable () async -> Void)?
  private var connectionBudget: NIOLoopBound<BridgeConnectionBudget>?
  private var connectionEventLoop: EventLoop?

  public init(
    appVersion: String, discoveryDirectory: URL, vault: any TokenVault = KeychainTokenVault()
  ) {
    self.appVersion = appVersion
    discovery = EndpointDiscovery(directory: discoveryDirectory)
    let clock: @Sendable () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }
    now = clock
    admission = RequestAdmission(vault: vault, now: clock)
    let limits = BridgeRequestLimits()
    self.limits = limits
    workBudget = BridgeWorkBudget(maximum: limits.maximumConcurrentWork)
    beforeResponse = nil
  }

  init(
    appVersion: String, discoveryDirectory: URL, vault: any TokenVault,
    now: @escaping @Sendable () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
    limits: BridgeRequestLimits, beforeResponse: (@Sendable () async -> Void)? = nil
  ) {
    self.appVersion = appVersion
    discovery = EndpointDiscovery(directory: discoveryDirectory)
    self.now = now
    admission = RequestAdmission(vault: vault, now: now)
    self.limits = limits
    workBudget = BridgeWorkBudget(maximum: limits.maximumConcurrentWork)
    self.beforeResponse = beforeResponse
  }

  init(
    appVersion: String, discoveryDirectory: URL, vault: any TokenVault,
    now: @escaping @Sendable () -> TimeInterval
  ) {
    self.init(
      appVersion: appVersion, discoveryDirectory: discoveryDirectory, vault: vault,
      now: now, limits: BridgeRequestLimits())
  }

  public func start() async throws -> BridgeEndpoint {
    guard !transitioning else { throw BridgeError.transitionInProgress }
    guard channel == nil else { throw BridgeError.alreadyRunning }
    transitioning = true
    defer { transitioning = false }
    let group = MultiThreadedEventLoopGroup(numberOfThreads: 1)
    let instanceID = UUID()
    let admission = self.admission
    let limits = self.limits
    let workBudget = self.workBudget
    let beforeResponse = self.beforeResponse
    let eventLoop = group.next()
    let budget = try await eventLoop.submit {
      NIOLoopBound(
        BridgeConnectionBudget(
          maximum: limits.maximumConnections,
          eventLoop: eventLoop), eventLoop: eventLoop)
    }.get()
    let store = SessionStore(instanceID: instanceID, appVersion: appVersion, now: now)
    sessionStore = store
    var bound: Channel?
    do {
      let channel = try await ServerBootstrap(group: group)
        .serverChannelOption(ChannelOptions.socketOption(.so_reuseaddr), value: 1)
        .childChannelInitializer { channel in
          guard budget.value.acquire(channel) else {
            channel.close(promise: nil)
            return channel.eventLoop.makeSucceededFuture(())
          }
          let acceptedAt = NIODeadline.now()
          return channel.pipeline.configureHTTPServerPipeline(
            withPipeliningAssistance: false, withErrorHandling: false
          ).flatMapThrowing {
            try channel.pipeline.syncOperations.addHandler(
              BridgeHTTPHandler(
                admission: admission, store: store, limits: limits,
                connections: budget, workBudget: workBudget, acceptedAt: acceptedAt,
                beforeResponse: beforeResponse))
          }
        }
        .bind(host: "127.0.0.1", port: 0).get()
      bound = channel
      guard let address = channel.localAddress, address.ipAddress == "127.0.0.1",
        let port = address.port, let port = UInt16(exactly: port), port > 0
      else { throw BridgeError.invalidEndpoint }
      let endpoint = BridgeEndpoint(port: port, serverInstanceID: instanceID, protocolVersion: 1)
      try discovery.publish(endpoint)
      self.channel = channel
      self.group = group
      self.endpoint = endpoint
      connectionBudget = budget
      connectionEventLoop = eventLoop
      return endpoint
    } catch {
      await store.stop()
      try? await bound?.close().get()
      try? await eventLoop.flatSubmit { budget.value.closeAll() }.get()
      try? await group.shutdownGracefully()
      throw error
    }
  }

  public func stop() async throws {
    guard !transitioning else { throw BridgeError.transitionInProgress }
    guard let channel, let group, let endpoint else { return }
    transitioning = true
    defer { transitioning = false }
    self.channel = nil
    self.group = nil
    self.endpoint = nil
    let budget = connectionBudget
    let eventLoop = connectionEventLoop
    connectionBudget = nil
    connectionEventLoop = nil
    await sessionStore?.stop()
    try? await channel.close().get()
    if let budget, let eventLoop {
      try? await eventLoop.flatSubmit { budget.value.closeAll() }.get()
    }
    try await group.shutdownGracefully()
    try discovery.remove(ifOwnedBy: endpoint.serverInstanceID)
  }

  /// Internal resource observation for lifecycle/cap tests; no payload or credential data.
  func resourceUsage() async -> BridgeResourceUsage {
    if let budget = connectionBudget, let eventLoop = connectionEventLoop,
      let usage = try? await eventLoop.submit({
        (budget.value.activeCount, budget.value.scheduledDeadlines)
      }).get()
    {
      return BridgeResourceUsage(
        connections: usage.0, scheduledDeadlines: usage.1,
        outstandingWork: workBudget.activeCount)
    }
    return BridgeResourceUsage(
      connections: 0, scheduledDeadlines: 0,
      outstandingWork: workBudget.activeCount)
  }

  /// The only token-bearing result is for an explicit UI create/copy action.
  public func createConnection() async throws -> ConnectionCredential {
    try await admission.createConnection()
  }
  public func connections() async throws -> [ConnectionMetadata] {
    try await admission.connections()
  }

  public func revokeConnection(_ connectorID: UUID) async throws {
    // Block state mutations before awaiting Keychain revocation, including already admitted requests.
    await sessionStore?.revoke(connectorID)
    try await admission.revokeConnection(connectorID)
  }

  public func state() async -> BridgeState? {
    await sessionStore?.state()
  }
}

enum BridgeError: Error {
  case alreadyRunning, invalidEndpoint, unsafeDiscovery, randomGeneration, transitionInProgress
}

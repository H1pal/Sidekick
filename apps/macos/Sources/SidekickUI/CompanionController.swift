import Combine
import Foundation
import SidekickBridge

public protocol CompanionBridgeClient: Sendable {
  func start() async throws -> BridgeEndpoint
  func stop() async throws
  func state() async -> BridgeState?
  func createConnection() async throws -> ConnectionCredential
  func connections() async throws -> [ConnectionMetadata]
  func revokeConnection(_ connectorID: UUID) async throws
}
extension LoopbackBridge: CompanionBridgeClient {}

public enum BridgeAvailability: String, Sendable {
  case stopped, starting, running, failed, stopping
}

@MainActor
public final class CompanionController: ObservableObject {
  @Published public private(set) var availability = BridgeAvailability.stopped
  @Published public private(set) var projects: [CompanionProject] = []
  @Published public private(set) var selectedProjectID: UUID?
  @Published public private(set) var connections: [ConnectionMetadata] = []
  @Published public private(set) var newCredential: ConnectionCredential?
  @Published public private(set) var connectionError: String?
  @Published public private(set) var credentialBusy = false
  public var didChange: (() -> Void)?
  private let bridge: any CompanionBridgeClient
  private let waitForPoll: @Sendable () async throws -> Void
  private let now: @Sendable () -> TimeInterval
  private var startup: Task<Void, Never>?
  private var shutdown: Task<Void, Never>?
  private var polling: Task<Void, Never>?
  private var stopping = false
  private var credentialGeneration = UUID()
  private var projection = CompanionProjection()
  private var lastState: BridgeState?
  private var lastNotifiedPresentation = PresentationState(
    availability: .stopped, projects: [], selectedProjectID: nil, statusText: "로컬 연결 중지")

  public init(
    bridge: any CompanionBridgeClient,
    waitForPoll: @escaping @Sendable () async throws -> Void = {
      try await Task.sleep(for: .milliseconds(250))
    },
    now: @escaping @Sendable () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }
  ) {
    self.bridge = bridge
    self.waitForPoll = waitForPoll
    self.now = now
  }

  public var selectedProject: CompanionProject? { projects.first { $0.id == selectedProjectID } }
  public var statusText: String {
    switch availability {
    case .starting: return "로컬 연결 시작 중"
    case .failed: return "로컬 연결 시작 실패 · 메뉴에서 다시 시도"
    case .stopping: return "로컬 연결 종료 중"
    case .stopped: return "로컬 연결 중지"
    case .running:
      if let selectedProject { return selectedProject.statusText }
      if let lastState, !lastState.stopped {
        let live = lastState.sessions.filter { !$0.expired }
        if live.contains(where: { !$0.stale }) { return "IDEA 연결됨 · 플러그인에서 프로젝트를 선택하세요" }
        if !live.isEmpty { return "IDEA 연결 응답 지연 · 연결 관리를 확인하세요" }
      }
      return "IDEA 미연결 · 연결 관리를 확인하세요"
    }
  }

  public func start() async {
    guard !Task.isCancelled, startup == nil, shutdown == nil, !stopping, availability != .running
    else { return }
    availability = .starting
    notifyPresentationIfChanged()
    let task = Task { await startBridge() }
    startup = task
    await task.value
    startup = nil
  }

  private func startBridge() async {
    do {
      _ = try await bridge.start()
      guard !stopping else { return }
      availability = .running
      await refresh()
      guard !stopping else { return }
      polling = Task { [weak self, waitForPoll] in
        do {
          while !Task.isCancelled {
            try await waitForPoll()
            try Task.checkCancellation()
            await self?.refresh()
          }
        } catch {
          // Cancellation ends this one polling lifetime.
        }
      }
    } catch {
      guard !stopping else { return }
      availability = .failed
      notifyPresentationIfChanged()
    }
  }

  public func stop() async {
    if let shutdown {
      await shutdown.value
      return
    }
    let task = Task { await finishStop() }
    shutdown = task
    await task.value
    shutdown = nil
  }

  private func finishStop() async {
    stopping = true
    availability = .stopping
    discardCredential()
    notifyPresentationIfChanged()
    polling?.cancel()
    await startup?.value
    await polling?.value
    polling = nil
    do { try await bridge.stop() } catch { connectionError = "로컬 연결 정리를 완료하지 못했습니다." }
    projects = []
    connections = []
    lastState = nil
    availability = .stopped
    stopping = false
    notifyPresentationIfChanged()
  }

  public func refresh() async {
    guard availability == .running, !stopping else { return }
    let state = await bridge.state()
    guard availability == .running, !stopping, !Task.isCancelled else { return }
    lastState = state
    updateProjection()
  }
  private func updateProjection() {
    let nextProjects = lastState.map { projection.projects(from: $0, now: now()) } ?? []
    if projects != nextProjects { projects = nextProjects }
    if !projects.contains(where: { $0.id == selectedProjectID }) {
      let nextSelection = projects.first?.id
      if selectedProjectID != nextSelection { selectedProjectID = nextSelection }
    }
    notifyPresentationIfChanged()
  }
  private func notifyPresentationIfChanged() {
    let current = PresentationState(
      availability: availability, projects: projects, selectedProjectID: selectedProjectID,
      statusText: statusText)
    guard current != lastNotifiedPresentation else { return }
    lastNotifiedPresentation = current
    didChange?()
  }
  public func selectProject(_ id: UUID) {
    guard selectedProjectID != id, projects.contains(where: { $0.id == id }) else { return }
    selectedProjectID = id
    notifyPresentationIfChanged()
  }
  public func acknowledgeFailure(_ runID: UUID) {
    projection.acknowledge(runID)
    updateProjection()
  }

  public func loadConnections() async {
    do {
      connections = try await bridge.connections()
      connectionError = nil
    } catch { connectionError = "연결 목록을 불러오지 못했습니다." }
  }
  public func createConnection() async {
    guard !credentialBusy, !stopping, availability == .running else { return }
    discardCredential()
    credentialBusy = true
    let generation = credentialGeneration
    defer { credentialBusy = false }
    do {
      let credential = try await bridge.createConnection()
      // Closing the window during a Keychain operation must never reveal a late secret.
      guard generation == credentialGeneration, !stopping, availability == .running else { return }
      newCredential = credential
      await loadConnections()
    } catch { connectionError = "연결 토큰을 생성하지 못했습니다." }
  }
  public func revokeConnection(_ id: UUID) async {
    guard !credentialBusy else { return }
    if newCredential?.connectorID == id { discardCredential() }
    credentialBusy = true
    defer { credentialBusy = false }
    do {
      try await bridge.revokeConnection(id)
      await loadConnections()
      await refresh()
    } catch { connectionError = "연결을 폐기하지 못했습니다. 다시 시도해 주세요." }
  }
  public func discardCredential() {
    credentialGeneration = UUID()
    newCredential = nil
  }
}

private struct PresentationState: Equatable {
  let availability: BridgeAvailability
  let projects: [CompanionProject]
  let selectedProjectID: UUID?
  let statusText: String
}

import Combine
import Foundation
import SidekickCore
import Testing

@testable import SidekickBridge
@testable import SidekickUI

@MainActor
struct CompanionControllerTests {
  @Test func startAndStopOwnTheBridgeLifetime() async throws {
    let bridge = FakeCompanionBridge()
    let controller = makeController(bridge)
    await controller.start()
    #expect(controller.availability == .running)
    #expect(await bridge.startCount == 1)
    await controller.stop()
    #expect(controller.availability == .stopped)
    #expect(await bridge.stopCount == 1)
  }
  @Test func quitDuringStartAndRepeatedQuitWaitForOneCleanup() async {
    let bridge = FakeCompanionBridge()
    await bridge.pauseStartup()
    let controller = makeController(bridge)
    let starting = Task { await controller.start() }
    while await bridge.startCount == 0 { await Task.yield() }
    let firstQuit = Task { await controller.stop() }
    while controller.availability != .stopping { await Task.yield() }
    let secondQuit = Task { await controller.stop() }
    #expect(await bridge.stopCount == 0)
    await bridge.releaseStartup()
    await starting.value
    await firstQuit.value
    await secondQuit.value
    #expect(controller.availability == .stopped)
    #expect(await bridge.stopCount == 1)
    #expect(await bridge.stateCount == 0)
  }
  @Test func failedStartCanRetryWithoutExposingRawErrors() async {
    let bridge = FakeCompanionBridge()
    await bridge.failNextStartup()
    let controller = makeController(bridge)
    await controller.start()
    #expect(controller.availability == .failed)
    #expect(!controller.statusText.contains("synthetic-secret-path"))
    await controller.start()
    #expect(controller.availability == .running)
    #expect(await bridge.startCount == 2)
    await controller.stop()
  }
  @Test func stopCancelsThePollingSleepAndDoesNotRestartPolling() async {
    let bridge = FakeCompanionBridge()
    let controller = makeController(bridge)
    await controller.start()
    #expect(await bridge.stateCount == 1)
    await controller.stop()
    await controller.refresh()
    #expect(await bridge.stateCount == 1)
  }
  @Test func credentialsAreDiscardedOnCloseNewRevokeAndShutdown() async {
    let bridge = FakeCompanionBridge()
    let controller = makeController(bridge)
    await controller.start()
    await controller.createConnection()
    let first = controller.newCredential?.connectorID
    #expect(first != nil)
    controller.discardCredential()
    #expect(controller.newCredential == nil)
    await controller.createConnection()
    let second = controller.newCredential?.connectorID
    #expect(second != first)
    await controller.createConnection()
    let third = controller.newCredential?.connectorID
    #expect(third != second)
    await controller.revokeConnection(third!)
    #expect(controller.newCredential == nil)
    #expect(await bridge.revoked == [third!])
    await controller.createConnection()
    await controller.stop()
    #expect(controller.newCredential == nil)
  }
  @Test func closingDuringTokenCreationPreventsALateSecretFromReappearing() async {
    let bridge = FakeCompanionBridge()
    let controller = makeController(bridge)
    await controller.start()
    await bridge.pauseCreation()
    let creating = Task { await controller.createConnection() }
    while await bridge.createCount == 0 { await Task.yield() }
    controller.discardCredential()
    await bridge.releaseCreation()
    await creating.value
    #expect(controller.newCredential == nil)
    await controller.stop()
  }
  @Test func projectlessConnectionPublishesConnectedAndStaleStatesWithoutSuggestingNewTokens() async
  {
    let bridge = FakeCompanionBridge()
    let controller = makeController(bridge)
    await controller.start()
    #expect(!controller.statusText.contains("토큰 생성"))
    #expect(controller.statusText.contains("연결 관리"))
    let server = UUID()
    let session = UUID()
    let connector = UUID()
    let client = UUID()
    var notifications = 0
    controller.didChange = { notifications += 1 }
    func state(stale: Bool) -> BridgeState {
      makeState(
        server: server,
        sessions: [
          BridgeSessionState(
            sessionID: session,
            connectorID: connector, clientInstanceID: client, expired: false, stale: stale,
            projects: [:], offlineProjectIDs: [], runs: [:])
        ])
    }
    await bridge.setState(state(stale: false))
    await controller.refresh()
    #expect(controller.projects.isEmpty)
    #expect(controller.statusText.contains("IDEA 연결됨"))
    #expect(controller.statusText.contains("프로젝트"))
    #expect(notifications == 1)
    await controller.refresh()
    #expect(notifications == 1)
    await bridge.setState(state(stale: true))
    await controller.refresh()
    #expect(controller.statusText.contains("연결 응답 지연"))
    #expect(notifications == 2)
    await controller.stop()
  }

  @Test func emptyServerAvailabilityTransitionsNotifyTheMenu() async {
    let controller = makeController(FakeCompanionBridge())
    var transitions: [BridgeAvailability] = []
    controller.didChange = { transitions.append(controller.availability) }
    await controller.start()
    #expect(transitions == [.starting, .running])
    await controller.refresh()
    #expect(transitions == [.starting, .running])
    await controller.stop()
    #expect(transitions == [.starting, .running, .stopping, .stopped])
  }

  @Test func unchangedRefreshDoesNotRepublishPresentationAndStateChangesNotifyOnce() async throws {
    let bridge = FakeCompanionBridge()
    let controller = makeController(bridge)
    let project = UUID()
    let server = UUID()
    let initial = makeState(
      server: server, sessions: [try makeSession(project: project, statuses: [.running])])
    await bridge.setState(initial)
    await controller.start()
    var notifications = 0
    var projectPublications = 0
    let subscription = controller.$projects.dropFirst().sink { _ in projectPublications += 1 }
    defer { subscription.cancel() }
    controller.didChange = { notifications += 1 }
    await controller.refresh()
    await controller.refresh()
    #expect(notifications == 0)
    #expect(projectPublications == 0)
    controller.selectProject(project)
    #expect(notifications == 0)
    await bridge.setState(
      makeState(server: server, sessions: [try makeSession(project: project, statuses: [.failed])]))
    await controller.refresh()
    #expect(notifications == 1)
    await controller.refresh()
    #expect(notifications == 1)
    #expect(projectPublications == 1)
    await controller.stop()
  }

  @Test func sameNameProjectsAreSelectedByIDAndFailureAckIsPerRun() async throws {
    let bridge = FakeCompanionBridge()
    let first = UUID()
    let second = UUID()
    let a = try makeSession(project: first, statuses: [.failed, .failed, .running])
    let b = try makeSession(project: second, statuses: [.cancelled])
    await bridge.setState(makeState(sessions: [a, b]))
    let controller = makeController(bridge)
    await controller.start()
    controller.selectProject(first)
    #expect(controller.selectedProject?.runningCount == 1)
    #expect(controller.selectedProject?.failedRunIDs.count == 2)
    let failure = controller.selectedProject!.failedRunIDs[0]
    controller.acknowledgeFailure(failure)
    #expect(controller.selectedProject?.failedRunIDs.count == 1)
    controller.selectProject(second)
    #expect(controller.selectedProject?.status == .cancelled)
    #expect(controller.selectedProject?.failedRunIDs.isEmpty == true)
    controller.selectProject(first)
    #expect(controller.selectedProject?.failedRunIDs.count == 1)
    await controller.stop()
  }
}

@MainActor
func makeController(_ bridge: any CompanionBridgeClient) -> CompanionController {
  CompanionController(bridge: bridge, waitForPoll: { try await Task.sleep(for: .seconds(3600)) })
}

actor FakeCompanionBridge: CompanionBridgeClient {
  var startCount = 0
  var stopCount = 0
  var stateCount = 0
  var createCount = 0
  var revoked: [UUID] = []
  var snapshot: BridgeState?
  let id = UUID()
  private var startPaused = false
  private var createPaused = false
  private var startupContinuation: CheckedContinuation<Void, Never>?
  private var creationContinuation: CheckedContinuation<Void, Never>?
  private var shouldFail = false
  func pauseStartup() { startPaused = true }
  func releaseStartup() {
    startPaused = false
    startupContinuation?.resume()
    startupContinuation = nil
  }
  func failNextStartup() { shouldFail = true }
  func pauseCreation() { createPaused = true }
  func releaseCreation() {
    createPaused = false
    creationContinuation?.resume()
    creationContinuation = nil
  }
  func setState(_ state: BridgeState) { snapshot = state }
  func start() async throws -> BridgeEndpoint {
    startCount += 1
    if startPaused { await withCheckedContinuation { startupContinuation = $0 } }
    if shouldFail {
      shouldFail = false
      throw NSError(domain: "synthetic-secret-path", code: 1)
    }
    return BridgeEndpoint(port: 12345, serverInstanceID: id, protocolVersion: 1)
  }
  func stop() { stopCount += 1 }
  func state() -> BridgeState? {
    stateCount += 1
    return snapshot
  }
  func createConnection() async -> ConnectionCredential {
    createCount += 1
    if createPaused { await withCheckedContinuation { creationContinuation = $0 } }
    return ConnectionCredential(connectorID: UUID(), token: "synthetic-ui-token")
  }
  func connections() -> [ConnectionMetadata] { [] }
  func revokeConnection(_ connectorID: UUID) { revoked.append(connectorID) }
}

func makeState(
  server: UUID = UUID(), sessions: [BridgeSessionState],
  finishes: [UUID: BridgeAcceptedFinish] = [:], runOwnerSessionIDs: [UUID: UUID]? = nil
) -> BridgeState {
  // Fixtures with duplicate run IDs must provide the authoritative owner explicitly.
  let owners =
    runOwnerSessionIDs
    ?? Dictionary(
      uniqueKeysWithValues: sessions.flatMap { session in
        session.runs.keys.map { ($0, session.sessionID) }
      })
  return BridgeState(
    serverInstanceID: server, stopped: false,
    latestAcceptedFinishByProject: finishes, runOwnerSessionIDs: owners, sessions: sessions)
}
func makeSession(
  project: UUID = UUID(), statuses: [RunStatus], expired: Bool = false,
  stale: Bool = false, runIDs: [UUID]? = nil, offline: Bool = false
) throws -> BridgeSessionState {
  let sessionID = UUID()
  let connectorID = UUID()
  var reducer = RunReducer(sessionID: sessionID, connectorID: connectorID)
  let runs = statuses.enumerated().map { index, status in
    let snapshotStatus = status == .interrupted ? RunStatus.running : status
    return RunSnapshotEntry(
      runID: runIDs?[index] ?? UUID(), projectID: project,
      displayName: "JUnit \(index)", sequence: status == .running ? 1 : 2, status: snapshotStatus,
      startedAt: "2026-10-22T10:00:00Z",
      finishedAt: snapshotStatus == .running ? nil : "2026-10-22T10:00:01Z",
      counts: status == .passed ? RunCounts(passed: 1, failed: 0, skipped: 0, total: 1) : nil)
  }
  _ = try reducer.apply(
    RunSnapshot(
      snapshotID: UUID(),
      projects: [RunProject(projectID: project, displayName: "Same Name")], runs: runs),
    sessionID: sessionID, connectorID: connectorID)
  if statuses.contains(.interrupted) { reducer.interruptRunningAfterRestart() }
  return BridgeSessionState(
    sessionID: sessionID, connectorID: connectorID, clientInstanceID: UUID(),
    expired: expired, stale: stale, projects: reducer.projects,
    offlineProjectIDs: offline ? [project] : [], runs: reducer.runs)
}

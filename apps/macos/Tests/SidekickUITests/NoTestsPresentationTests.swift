import Foundation
import SidekickCore
import Testing

@testable import SidekickBridge
@testable import SidekickUI

struct NoTestsPresentationTests {
  @Test(arguments: [ProjectConnection.connected, .stale, .offline])
  func sharedNoTestsFixtureExplainsZeroExecution(_ connection: ProjectConnection) throws {
    for counts in [
      RunCounts(passed: 0, failed: 0, skipped: 0, total: 0),
      RunCounts(passed: 0, failed: 0, skipped: 3, total: 3),
    ] {
      let value = try projectedFixture(connection: connection) { batch in
        guard case .finished(var finished) = batch.events[1].data else {
          throw CocoaError(.coderInvalidValue)
        }
        finished.counts = counts
        batch.events[1].data = .finished(finished)
      }
      let expected: String
      switch connection {
      case .connected: expected = "실행된 테스트 없음"
      case .stale: expected = "연결 응답 지연 · 마지막 상태: 실행된 테스트 없음"
      case .offline: expected = "연결 끊김 · 마지막 상태: 실행된 테스트 없음"
      }
      #expect(value.statusText == expected)
      #expect(value.status == .unknown)
      #expect(value.reason == .noTests)
      #expect(value.runs.first?.counts == counts)
      #expect(value.runs.first?.status == .unknown)
      #expect(value.runs.first?.reason == .noTests)
      #expect(value.runningCount == 0)
      #expect(value.failedRunIDs.isEmpty)
      #expect(!value.successBadge)
    }
  }

  @Test(arguments: [RunReason?.none, .some(.incompleteResults)])
  func otherUnknownReasonsRemainUnconfirmed(_ reason: RunReason?) throws {
    let value = try projectedFixture { batch in
      guard case .finished(var finished) = batch.events[1].data else {
        throw CocoaError(.coderInvalidValue)
      }
      finished.reason = reason
      batch.events[1].data = .finished(finished)
    }
    #expect(value.statusText == "결과 미확정")
    #expect(value.status == .unknown)
    #expect(!value.successBadge)
  }

  @Test func runningRunTakesPriorityOverNoTestsResult() throws {
    let value = try projectedFixture { batch in
      var running = batch.events[0]
      running.eventID = UUID()
      running.runID = UUID()
      batch.events.append(running)
    }
    #expect(value.statusText == "실행 중 1개")
    #expect(value.status == .running)
    #expect(value.runningCount == 1)
    #expect(value.runs.contains { $0.status == .unknown && $0.reason == .noTests })
    #expect(!value.successBadge)
  }

  @Test(arguments: ["events-failed", "events-cancelled"])
  func failureAndCancellationKeepTheirPresentation(_ fixture: String) throws {
    let value = try projectedFixture(fixture)
    #expect(value.statusText == (fixture == "events-failed" ? "테스트 실패" : "사용자 취소"))
    #expect(!value.successBadge)
  }

  private func projectedFixture(
    _ fixture: String = "events-no-tests", connection: ProjectConnection = .connected,
    change: (inout RunEventBatch) throws -> Void = { _ in }
  ) throws -> CompanionProject {
    let sessionID = UUID()
    let connectorID = UUID()
    let serverID = UUID()
    var reducer = RunReducer(sessionID: sessionID, connectorID: connectorID)
    let snapshot = try JSONDecoder().decode(RunSnapshot.self, from: fixtureData("snapshot-initial"))
    _ = try reducer.apply(snapshot, sessionID: sessionID, connectorID: connectorID)
    var batch = try JSONDecoder().decode(RunEventBatch.self, from: fixtureData(fixture))
    let finish = batch.events[1]
    try change(&batch)
    func session(_ reducer: RunReducer) -> BridgeSessionState {
      BridgeSessionState(
        sessionID: sessionID, connectorID: connectorID, clientInstanceID: UUID(),
        expired: false, stale: connection == .stale, projects: reducer.projects,
        offlineProjectIDs: connection == .offline ? [finish.projectID] : [], runs: reducer.runs)
    }
    var projection = CompanionProjection()
    _ = projection.projects(from: makeState(server: serverID, sessions: [session(reducer)]), now: 0)
    _ = try reducer.apply(batch, sessionID: sessionID, connectorID: connectorID)
    let state = makeState(
      server: serverID, sessions: [session(reducer)],
      finishes: [
        finish.projectID: BridgeAcceptedFinish(runID: finish.runID, eventID: finish.eventID)
      ])
    return try #require(
      projection.projects(from: state, now: 1).first { $0.id == finish.projectID })
  }

  private func fixtureData(_ name: String) throws -> Data {
    let root = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent()
    return try Data(contentsOf: root.appendingPathComponent("contracts/fixtures/\(name).json"))
  }
}

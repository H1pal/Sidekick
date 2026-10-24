import Foundation
import SidekickCore
import Testing

@testable import SidekickBridge
@testable import SidekickUI

struct CompanionProjectionTests {
  @Test func staleOfflineAndExpiredRunningAreNeverHealthyActiveRuns() throws {
    let project = UUID()
    let run = UUID()
    for (expired, stale, offline) in [
      (true, false, false), (false, true, false), (false, false, true),
    ] {
      var projection = CompanionProjection()
      let session = try makeSession(
        project: project, statuses: [.running], expired: expired,
        stale: stale, runIDs: [run], offline: offline)
      let value = try #require(
        projection.projects(from: makeState(sessions: [session]), now: 0).first)
      #expect(value.runningCount == 0)
      #expect(value.connection != .connected)
      #expect(value.statusText.contains("미확인"))
    }
    let old = try makeSession(
      project: project, statuses: [.interrupted], expired: true, runIDs: [run])
    let active = try makeSession(project: project, statuses: [.running], runIDs: [run])
    var projection = CompanionProjection()
    let value = try #require(
      projection.projects(
        from: makeState(sessions: [old, active], runOwnerSessionIDs: [run: active.sessionID]),
        now: 0
      ).first)
    #expect(value.runningCount == 1)
    #expect(value.runs.count == 1)
    #expect(value.connection == .connected)
  }
  @Test func expiredRunRestorationNeverDependsOnSessionUUIDOrArrayOrder() throws {
    let project = UUID(uuidString: "30000000-0000-4000-8000-000000000001")!
    let run = UUID(uuidString: "20000000-0000-4000-8000-000000000001")!
    let low = UUID(uuidString: "60000000-0000-4000-8000-000000000001")!
    let high = UUID(uuidString: "60000000-0000-4000-8000-000000000002")!
    let connector = UUID()
    for (oldID, restoredID) in [(low, high), (high, low)] {
      func session(_ id: UUID, status: RunStatus) throws -> BridgeSessionState {
        let source = try makeSession(
          project: project, statuses: [status], expired: true, runIDs: [run])
        return BridgeSessionState(
          sessionID: id, connectorID: connector,
          clientInstanceID: source.clientInstanceID, expired: true, stale: false,
          projects: source.projects, offlineProjectIDs: [], runs: source.runs)
      }
      let old = try session(oldID, status: .interrupted)
      let restored = try session(restoredID, status: .passed)
      // A third session opts out of the project after restoring the old run in S2.
      let active = BridgeSessionState(
        sessionID: UUID(), connectorID: connector,
        clientInstanceID: UUID(), expired: false, stale: false,
        projects: [:], offlineProjectIDs: [], runs: [:])
      for sessions in [[old, restored, active], [active, restored, old]] {
        var projection = CompanionProjection()
        let value = try #require(
          projection.projects(
            from: makeState(sessions: sessions, runOwnerSessionIDs: [run: restoredID]), now: 0
          ).first)
        #expect(value.status == .passed)
        #expect(value.runs.count == 1)
        #expect(value.runs.first?.status == .passed)
        #expect(value.connection == .offline)
        #expect(value.runningCount == 0)
        #expect(!value.successBadge)
      }
    }
  }

  @Test func receiveCursorControlsRepresentativeAndSuccessIsNeverReplayed() throws {
    let project = UUID()
    let passed = UUID()
    let failed = UUID()
    let server = UUID()
    let session = try makeSession(
      project: project, statuses: [.passed, .failed], runIDs: [passed, failed])
    let initial = BridgeAcceptedFinish(runID: failed, eventID: UUID())
    let next = BridgeAcceptedFinish(runID: passed, eventID: UUID())
    var projection = CompanionProjection()
    let baseline = makeState(server: server, sessions: [session], finishes: [project: initial])
    #expect(projection.projects(from: baseline, now: 10).first?.status == .failed)
    let accepted = makeState(server: server, sessions: [session], finishes: [project: next])
    let first = projection.projects(from: accepted, now: 11).first!
    #expect(first.status == .passed)
    #expect(first.successBadge)
    #expect(first.failedRunIDs == [failed])
    #expect(projection.projects(from: accepted, now: 20.99).first?.successBadge == true)
    #expect(projection.projects(from: accepted, now: 21).first?.successBadge == false)
    #expect(projection.projects(from: accepted, now: 22).first?.successBadge == false)
    let restarted = makeState(sessions: [session], finishes: [project: next])
    #expect(projection.projects(from: restarted, now: 23).first?.successBadge == false)
  }
  @Test func snapshotRestoresEachOutcomeWithoutProducingAnAnnouncement() throws {
    for status in [RunStatus.passed, .failed, .cancelled, .unknown, .interrupted] {
      var projection = CompanionProjection()
      let value = projection.projects(
        from: makeState(sessions: [try makeSession(statuses: [status])]), now: 0
      ).first!
      #expect(value.status == status)
      #expect(!value.successBadge)
      if status != .passed { #expect(!value.statusText.contains("통과")) }
    }
  }
}

import Foundation
import Testing

@testable import SidekickBridge

private let ownerA = UUID(uuidString: "70000000-0000-4000-8000-000000000001")!
private let ownerB = UUID(uuidString: "70000000-0000-4000-8000-000000000002")!
private let projectA = "30000000-0000-4000-8000-000000000001"
private let projectB = "30000000-0000-4000-8000-000000000003"
private let runA = UUID(uuidString: "20000000-0000-4000-8000-000000000001")!

func bridgeFixture(_ name: String) throws -> Data {
  let root = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()
  return try Data(contentsOf: root.appendingPathComponent("contracts/fixtures/\(name).json"))
}

func changedJSON(_ data: Data, _ change: (inout [String: Any]) -> Void) throws -> Data {
  var object = try responseObject(data)
  change(&object)
  return try JSONSerialization.data(withJSONObject: object)
}

private func store(_ clock: TestClock = TestClock()) -> SessionStore {
  SessionStore(instanceID: UUID(), appVersion: "0.1-test", now: { clock.now })
}

private func call(
  _ store: SessionStore, owner: UUID = ownerA, path: String = "/v1/sessions",
  method: String = "POST",
  key: String = UUID().uuidString, body: Data = Data()
) async -> BridgeAPIResponse {
  await store.respond(
    to: BridgeAPIRequest(
      connectorID: owner, method: method, path: path, idempotencyKeys: [key],
      contentTypes: ["application/json; charset=utf-8"], body: body))
}

private func register(_ store: SessionStore, owner: UUID = ownerA) async throws -> String {
  let result = await call(store, owner: owner, body: try registrationBody())
  #expect(result.status == 201)
  return try #require(responseObject(result.body)["session_id"] as? String)
}

private func initialSnapshot(_ store: SessionStore, session: String, owner: UUID = ownerA)
  async throws
{
  let result = await call(
    store, owner: owner, path: "/v1/sessions/\(session)/snapshot", method: "PUT",
    body: try bridgeFixture("snapshot-initial"))
  #expect(result.status == 200)
}

struct SessionStoreTests {
  @Test func sharedSessionFixturesDecodeWithoutLosingKnownFields() throws {
    let decoder = JSONDecoder()
    let request = try decoder.decode(
      SessionRegistrationRequest.self, from: bridgeFixture("session-register-request"))
    #expect(request.clientInstanceID.uuidString == "80000000-0000-4000-8000-000000000001")
    #expect(request.capabilities == ["junit_status", "open_run_result"])
    let response = try decoder.decode(
      SessionRegistrationResponse.self, from: bridgeFixture("session-register-response"))
    #expect(response.connectorID == ownerA)
    #expect(response.heartbeatIntervalSeconds == 15)
    #expect(response.staleAfterSeconds == 45)
    let health = try decoder.decode(Health.self, from: bridgeFixture("health"))
    #expect(health.serverInstanceID == response.serverInstanceID)
    #expect(health.protocolVersion == 1)
  }

  @Test func registrationComparesKnownUTF8PayloadAndIgnoresUnknownProperties() async throws {
    let store = store()
    let body = try registrationBody(version: "\u{00e9}")
    let first = await call(store, key: "same", body: body)
    let unknown = try changedJSON(body) { $0["future"] = ["ignored": true] }
    let retried = await call(store, key: "same", body: unknown)
    #expect(retried.status == 200)
    #expect(retried.body == first.body)
    let changed = await call(store, key: "same", body: try registrationBody(version: "e\u{0301}"))
    #expect(changed.status == 409)
    #expect(try errorCode(changed.body) == "IDEMPOTENCY_CONFLICT")
    #expect(await store.state().sessions.count == 1)
  }

  @Test func invalidRegistrationCannotReplaceTheActiveSession() async throws {
    let store = store()
    let session = try await register(store)
    let base = try registrationBody()
    let changes: [(String, Any)] = [
      ("client_instance_id", "invalid"), ("plugin_version", ""),
      ("plugin_version", String(repeating: "e\u{0301}", count: 61)),
      ("ide_build", "line\nbreak"), ("ide_build", "\u{0085}"),
      ("capabilities", ["junit_status", "junit_status"]), ("capabilities", ["shell"]),
      ("protocol_version", "1"),
    ]
    for (field, value) in changes {
      #expect(await call(store, body: try changedJSON(base) { $0[field] = value }).status == 422)
    }
    let mismatch = await call(store, body: try changedJSON(base) { $0["protocol_version"] = 2 })
    #expect(mismatch.status == 409)
    #expect(try errorCode(mismatch.body) == "PROTOCOL_MISMATCH")
    for key in ["", "white space", String(repeating: "x", count: 121), "\u{00e9}", "line\nbreak"] {
      #expect(await call(store, key: key, body: base).status == 422)
    }
    #expect(await call(store, path: "/v1/sessions/\(session)/heartbeat").status == 204)
    #expect(await store.state().sessions.count == 1)
    let scalarBoundary = try changedJSON(base) {
      $0["plugin_version"] = String(repeating: "e\u{0301}", count: 60)
      $0["capabilities"] = [String]()
    }
    #expect(await call(store, body: scalarBoundary).status == 201)
  }

  @Test func staleThresholdIsMonotonicAndHeartbeatDoesNotFinishRuns() async throws {
    let clock = TestClock()
    let store = store(clock)
    let session = try await register(store)
    try await initialSnapshot(store, session: session)
    let started = try changedJSON(bridgeFixture("events-passed")) {
      $0["events"] = Array(($0["events"] as! [[String: Any]]).prefix(1))
    }
    #expect(await call(store, path: "/v1/sessions/\(session)/events", body: started).status == 200)
    clock.advance(by: 44.999)
    #expect(await store.state().sessions.first?.stale == false)
    clock.advance(by: 0.001)
    let stale = try #require(await store.state().sessions.first)
    #expect(stale.stale)
    #expect(!stale.expired)
    #expect(stale.runs[runA]?.status == .running)
    #expect(await call(store, path: "/v1/sessions/\(session)/heartbeat").status == 204)
    #expect(await store.state().sessions.first?.stale == false)
    clock.advance(by: -1)
    #expect(await store.state().sessions.first?.stale == false)
  }

  @Test func eventsAreAtomicAndReportDecodeAndReducerFailureIndexes() async throws {
    let store = store()
    let session = try await register(store)
    try await initialSnapshot(store, session: session)
    let path = "/v1/sessions/\(session)/events"
    let base = try bridgeFixture("events-passed")
    for mode in ["type", "status", "counts", "gap"] {
      let bad = try changedJSON(base) { object in
        var events = object["events"] as! [[String: Any]]
        var data = events[1]["data"] as! [String: Any]
        switch mode {
        case "type": events[1]["type"] = "run.unknown"
        case "status": data["status"] = "success"
        case "counts": data["counts"] = ["passed": 1, "failed": 0, "skipped": 0, "total": 2]
        default: events[1]["sequence"] = 3
        }
        events[1]["data"] = data
        object["events"] = events
      }
      let result = await call(store, path: path, body: bad)
      #expect(result.status == (mode == "gap" ? 409 : 422))
      let error = try #require(responseObject(result.body)["error"] as? [String: Any])
      #expect((error["details"] as? [String: Any])?["event_index"] as? Int == 1)
      #expect(await store.state().sessions.first?.runs.isEmpty == true)
    }
    let accepted = await call(store, path: path, body: base)
    #expect(accepted.status == 200)
    #expect((try responseObject(accepted.body)["accepted_event_ids"] as? [String])?.count == 2)
    let duplicate = await call(
      store, path: path, body: try changedJSON(base) { $0["optional_future"] = 1 })
    #expect((try responseObject(duplicate.body)["duplicate_event_ids"] as? [String])?.count == 2)
    let conflict = try changedJSON(base) { object in
      var events = object["events"] as! [[String: Any]]
      events[0]["occurred_at"] = "2026-10-18T03:10:00.0Z"
      object["events"] = events
    }
    #expect(await call(store, path: path, body: conflict).status == 409)
    #expect(await store.state().sessions.first?.runs[runA]?.status == .passed)
  }

  @Test func rejectedSnapshotCannotClaimGlobalProjectOrRunOwnership() async throws {
    let store = store()
    let first = try await register(store)
    try await initialSnapshot(store, session: first)
    #expect(
      await call(
        store, path: "/v1/sessions/\(first)/events", body: try bridgeFixture("events-passed")
      ).status == 200)
    let second = try await register(store, owner: ownerB)
    #expect(
      await call(
        store, owner: ownerB, path: "/v1/sessions/\(second)/snapshot", method: "PUT",
        body: try bridgeFixture("snapshot-initial")
      ).status == 403)
    let conflicting = try JSONSerialization.data(withJSONObject: [
      "snapshot_id": UUID().uuidString,
      "projects": [["project_id": projectB, "display_name": "Other"]],
      "runs": [
        [
          "run_id": runA.uuidString, "project_id": projectB, "display_name": "Tests", "sequence": 1,
          "status": "running", "started_at": "2026-10-18T03:10:00Z",
        ]
      ],
    ])
    #expect(
      await call(
        store, owner: ownerB, path: "/v1/sessions/\(second)/snapshot", method: "PUT",
        body: conflicting
      ).status == 403)
    #expect(
      await call(store, path: "/v1/sessions/\(first)/snapshot", method: "PUT", body: conflicting)
        .status == 403)
    let freeProject = try changedJSON(conflicting) { $0["runs"] = [Any]() }
    #expect(
      await call(store, path: "/v1/sessions/\(first)/snapshot", method: "PUT", body: freeProject)
        .status == 200)
    #expect(
      await call(
        store, owner: ownerB, path: "/v1/sessions/\(second)/snapshot", method: "PUT",
        body: freeProject
      ).status == 403)
  }

  @Test func newSessionMustUseSnapshotToMigrateRuns() async throws {
    let store = store()
    let first = try await register(store)
    try await initialSnapshot(store, session: first)
    let events = try bridgeFixture("events-passed")
    let started = try changedJSON(events) {
      $0["events"] = Array(($0["events"] as! [[String: Any]]).prefix(1))
    }
    #expect(await call(store, path: "/v1/sessions/\(first)/events", body: started).status == 200)
    let second = try await register(store)
    #expect(
      await store.state().sessions.first(where: { $0.sessionID.uuidString == first })?.runs[runA]?
        .status == .interrupted)
    try await initialSnapshot(store, session: second)
    #expect(await call(store, path: "/v1/sessions/\(first)/events", body: events).status == 410)
    #expect(await call(store, path: "/v1/sessions/\(second)/events", body: started).status == 409)
    let finished = try changedJSON(events) {
      $0["events"] = Array(($0["events"] as! [[String: Any]]).suffix(1))
    }
    #expect(await call(store, path: "/v1/sessions/\(second)/events", body: finished).status == 409)
    let snapshot = try JSONSerialization.data(withJSONObject: [
      "snapshot_id": UUID().uuidString,
      "projects": [["project_id": projectA, "display_name": "JUnit project"]],
      "runs": [
        [
          "run_id": runA.uuidString, "project_id": projectA, "display_name": "ExampleTest",
          "sequence": 1,
          "status": "running", "started_at": "2026-10-18T03:10:00Z",
        ]
      ],
    ])
    let path = "/v1/sessions/\(second)/snapshot"
    let accepted = await call(store, path: path, method: "PUT", body: snapshot)
    #expect(accepted.status == 200)
    #expect(await call(store, path: path, method: "PUT", body: snapshot).body == accepted.body)
    let conflict = try changedJSON(snapshot) { $0["runs"] = [Any]() }
    #expect(await call(store, path: path, method: "PUT", body: conflict).status == 409)
    #expect(await call(store, path: "/v1/sessions/\(second)/events", body: finished).status == 200)
    #expect(
      await store.state().sessions.first(where: { $0.sessionID.uuidString == second })?.runs[runA]?
        .status == .passed)
  }

  @Test func exportedRunOwnerFollowsAuthoritativeSnapshotAcrossExpiredSessionsAndOptOut()
    async throws
  {
    let store = store()
    let first = try await register(store)
    try await initialSnapshot(store, session: first)
    let started = try changedJSON(bridgeFixture("events-passed")) {
      $0["events"] = Array(($0["events"] as! [[String: Any]]).prefix(1))
    }
    #expect(await call(store, path: "/v1/sessions/\(first)/events", body: started).status == 200)
    let original = await store.state()
    #expect(original.runOwnerSessionIDs == [runA: UUID(uuidString: first)!])
    let second = try await register(store)
    let completed = try JSONSerialization.data(withJSONObject: [
      "snapshot_id": UUID().uuidString,
      "projects": [["project_id": projectA, "display_name": "Restored project"]],
      "runs": [
        [
          "run_id": runA.uuidString, "project_id": projectA,
          "display_name": "Restored JUnit", "sequence": 2, "status": "passed",
          "started_at": "2026-10-18T03:10:00Z", "finished_at": "2026-10-18T03:10:01Z",
          "counts": ["passed": 1, "failed": 0, "skipped": 0, "total": 1], "reason": NSNull(),
        ]
      ],
    ])
    #expect(
      await call(store, path: "/v1/sessions/\(second)/snapshot", method: "PUT", body: completed)
        .status == 200)
    let restored = await store.state()
    #expect(restored.runOwnerSessionIDs == [runA: UUID(uuidString: second)!])
    #expect(
      restored.sessions.first { $0.sessionID.uuidString == first }?.runs[runA]?.status
        == .interrupted)
    #expect(
      restored.sessions.first { $0.sessionID.uuidString == second }?.runs[runA]?.status == .passed)
    let third = try await register(store)
    let optOut = try JSONSerialization.data(withJSONObject: [
      "snapshot_id": UUID().uuidString, "projects": [], "runs": [],
    ])
    #expect(
      await call(store, path: "/v1/sessions/\(third)/snapshot", method: "PUT", body: optOut).status
        == 200)
    let optedOut = await store.state()
    #expect(optedOut.runOwnerSessionIDs == [runA: UUID(uuidString: second)!])
    #expect(optedOut.sessions.filter { $0.expired }.count == 2)
    #expect(optedOut.sessions.first { $0.sessionID.uuidString == third }?.projects.isEmpty == true)
    #expect(
      optedOut.sessions.first { $0.sessionID.uuidString == second }?.runs[runA]?.status == .passed)
    // State export is a value snapshot, and restoring history does not invent a finish notification.
    #expect(original.runOwnerSessionIDs == [runA: UUID(uuidString: first)!])
    #expect(optedOut.latestAcceptedFinishByProject.isEmpty)
  }

  @Test func revocationStopAndCancellationRejectAlreadyAuthenticatedRequests() async throws {
    let store = store()
    let session = try await register(store)
    await store.revoke(ownerA)
    #expect(await call(store, path: "/v1/sessions/\(session)/heartbeat").status == 401)
    #expect(await call(store, body: try registrationBody()).status == 401)
    #expect(await store.state().sessions.first?.expired == true)
    let another = try await register(store, owner: ownerB)
    await store.stop()
    #expect(
      await call(store, owner: ownerB, path: "/v1/sessions/\(another)/heartbeat").status == 410)
    #expect(await store.state().stopped)
    let fresh = SessionStore(instanceID: UUID(), appVersion: "test", now: { 0 })
    let body = try registrationBody()
    let cancelled = Task {
      withUnsafeCurrentTask { $0?.cancel() }
      return await call(fresh, body: body)
    }
    #expect(await cancelled.value.status == 410)
    #expect(await fresh.state().sessions.isEmpty)
  }
}

extension SessionStoreTests {
  @Test func latestFinishUsesServerAcceptanceOrderAndNeverReplaysSnapshotsOrDuplicates()
    async throws
  {
    let store = store()
    let session = try await register(store)
    try await initialSnapshot(store, session: session)
    let template = try responseObject(bridgeFixture("events-passed"))["events"] as! [[String: Any]]
    var events = [[String: Any]]()
    for _ in 0..<3 {
      let run = UUID().uuidString
      for var event in template {
        event["run_id"] = run
        event["event_id"] = UUID().uuidString
        // Deliberately misleading wall clocks: array acceptance order is authoritative.
        let time = events.count < 2 ? "9999-12-31T23:59:59Z" : "0001-01-01T00:00:00Z"
        event["occurred_at"] = time
        if var detail = event["data"] as? [String: Any], detail["finished_at"] != nil {
          detail["finished_at"] = time
          event["data"] = detail
        }
        events.append(event)
      }
    }
    let expectedRun = UUID(uuidString: events[5]["run_id"] as! String)!
    let expectedEvent = UUID(uuidString: events[5]["event_id"] as! String)!
    // A duplicate earlier finish in the SAME batch must not become the latest acceptance.
    events.append(events[1])
    let body = try JSONSerialization.data(withJSONObject: ["events": events])
    let path = "/v1/sessions/\(session)/events"
    #expect(await call(store, path: path, body: body).status == 200)
    let project = UUID(uuidString: projectA)!
    #expect(await store.state().latestAcceptedFinishByProject[project]?.runID == expectedRun)
    #expect(await store.state().latestAcceptedFinishByProject[project]?.eventID == expectedEvent)
    #expect(await call(store, path: path, body: body).status == 200)
    var ignored = events[0]
    ignored["event_id"] = UUID().uuidString
    let ignoredBody = try JSONSerialization.data(withJSONObject: ["events": [ignored]])
    #expect(await call(store, path: path, body: ignoredBody).status == 200)
    let snapshot = try changedJSON(bridgeFixture("snapshot-initial")) {
      $0["snapshot_id"] = UUID().uuidString
    }
    #expect(
      await call(store, path: "/v1/sessions/\(session)/snapshot", method: "PUT", body: snapshot)
        .status == 200)
    #expect(await store.state().latestAcceptedFinishByProject[project]?.eventID == expectedEvent)
  }
}

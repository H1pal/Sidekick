import Foundation
import Testing

@testable import SidekickBridge

private let clientID = "80000000-0000-4000-8000-000000000001"

func registrationBody(client: String = clientID, version: String = "0.1-test") throws -> Data {
  try JSONSerialization.data(withJSONObject: [
    "client_instance_id": client, "plugin_version": version, "ide_build": "261.1",
    "protocol_version": 1, "capabilities": ["junit_status", "open_run_result"],
  ])
}

func sessionRequest(
  _ endpoint: BridgeEndpoint, _ credential: ConnectionCredential, path: String = "/v1/sessions",
  key: String = UUID().uuidString, body: Data? = nil, method: String = "POST"
) async throws -> (Data, HTTPURLResponse) {
  try await request(
    endpoint, token: credential.token, path: path, method: method,
    headers: ["Idempotency-Key": key, "Content-Type": "application/json; charset=utf-8"], body: body
  )
}

func responseObject(_ data: Data) throws -> [String: Any] {
  try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
}

struct SessionAPITests {
  @Test func registrationIsConnectorScopedAndRetriesPreserveTheSession() async throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let bridge = LoopbackBridge(
      appVersion: "test", discoveryDirectory: directory, vault: InMemoryTokenVault())
    let first = try await bridge.createConnection()
    let second = try await bridge.createConnection()
    let endpoint = try await bridge.start()
    let key = UUID().uuidString
    let body = try registrationBody()
    let created = try await sessionRequest(endpoint, first, key: key, body: body)
    #expect(created.1.statusCode == 201)
    let object = try responseObject(created.0)
    #expect(
      Set(object.keys) == [
        "session_id", "connector_id", "server_instance_id", "heartbeat_interval_seconds",
        "stale_after_seconds",
      ])
    #expect(object["connector_id"] as? String == first.connectorID.uuidString)
    #expect(object["server_instance_id"] as? String == endpoint.serverInstanceID.uuidString)
    #expect(object["heartbeat_interval_seconds"] as? Int == 15)
    #expect(object["stale_after_seconds"] as? Int == 45)
    let retried = try await sessionRequest(endpoint, first, key: key, body: body)
    #expect(retried.1.statusCode == 200)
    #expect(retried.0 == created.0)
    let conflicting = try await sessionRequest(
      endpoint, first, key: key, body: registrationBody(version: "changed"))
    #expect(conflicting.1.statusCode == 409)
    #expect(try errorCode(conflicting.0) == "IDEMPOTENCY_CONFLICT")
    let independent = try await sessionRequest(endpoint, second, key: key, body: body)
    #expect(independent.1.statusCode == 201)
    #expect(
      try responseObject(independent.0)["session_id"] as? String != object["session_id"] as? String)
    try await bridge.stop()
  }

  @Test func heartbeatUsesTokenOwnershipAndSupersededSessionsExpire() async throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let bridge = LoopbackBridge(
      appVersion: "test", discoveryDirectory: directory, vault: InMemoryTokenVault())
    let first = try await bridge.createConnection()
    let second = try await bridge.createConnection()
    let endpoint = try await bridge.start()
    let key = UUID().uuidString
    let created = try await sessionRequest(endpoint, first, key: key, body: registrationBody())
    let id = try #require(responseObject(created.0)["session_id"] as? String)
    let path = "/v1/sessions/\(id)/heartbeat"
    let heartbeat = try await sessionRequest(endpoint, first, path: path)
    #expect(heartbeat.1.statusCode == 204)
    #expect(heartbeat.0.isEmpty)
    #expect(heartbeat.1.value(forHTTPHeaderField: "Content-Length") == nil)
    #expect(heartbeat.1.value(forHTTPHeaderField: "Content-Type") == nil)
    let raw = try await rawExchange(
      port: endpoint.port,
      request:
        "POST \(path) HTTP/1.1\r\nHost: 127.0.0.1:\(endpoint.port)\r\nAuthorization: Bearer \(first.token)\r\nContent-Length: 0\r\n\r\n"
    )
    #expect(raw.response.hasPrefix("HTTP/1.1 204"))
    #expect(raw.closed)
    #expect(!raw.response.lowercased().contains("content-length:"))
    #expect(!raw.response.lowercased().contains("content-type:"))
    #expect(!raw.response.lowercased().contains("transfer-encoding:"))
    #expect(raw.response.components(separatedBy: "\r\n\r\n").last == "")
    #expect(try await sessionRequest(endpoint, second, path: path).1.statusCode == 403)
    #expect(
      try await sessionRequest(endpoint, first, path: path, body: Data("{}".utf8)).1.statusCode
        == 422)
    #expect(try await sessionRequest(endpoint, first, body: registrationBody()).1.statusCode == 201)
    #expect(try await sessionRequest(endpoint, first, path: path).1.statusCode == 410)
    let expiredRetry = try await sessionRequest(endpoint, first, key: key, body: registrationBody())
    #expect(expiredRetry.1.statusCode == 410)
    #expect(try errorCode(expiredRetry.0) == "SESSION_EXPIRED")
    try await bridge.stop()
  }
}

extension SessionAPITests {
  @Test func bodyRoutesRejectNonUTF8JSONEvenWhenFoundationCanAutodetectIt() async throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let bridge = LoopbackBridge(
      appVersion: "test", discoveryDirectory: directory, vault: InMemoryTokenVault())
    let credential = try await bridge.createConnection()
    let endpoint = try await bridge.start()
    let text = String(decoding: try registrationBody(), as: UTF8.self)
    for encoding in [
      String.Encoding.utf16LittleEndian, .utf16BigEndian, .utf32LittleEndian, .utf32BigEndian,
    ] {
      let result = try await sessionRequest(endpoint, credential, body: text.data(using: encoding)!)
      #expect(result.1.statusCode == 400)
      #expect(try errorCode(result.0) == "INVALID_JSON")
    }
    #expect(await bridge.state()?.sessions.isEmpty == true)
    try await bridge.stop()
  }
}

extension SessionAPITests {
  @Test func actualTCPEventsSnapshotsAndTwoConnectorsNeverMixState() async throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let bridge = LoopbackBridge(
      appVersion: "test", discoveryDirectory: directory, vault: InMemoryTokenVault())
    let first = try await bridge.createConnection()
    let second = try await bridge.createConnection()
    let endpoint = try await bridge.start()
    let registration = try await sessionRequest(endpoint, first, body: registrationBody())
    let firstID = try #require(responseObject(registration.0)["session_id"] as? String)
    let other = try await sessionRequest(endpoint, second, body: registrationBody())
    let secondID = try #require(responseObject(other.0)["session_id"] as? String)
    let snapshotPath = "/v1/sessions/\(firstID)/snapshot"
    let eventsPath = "/v1/sessions/\(firstID)/events"
    let initial = try bridgeFixture("snapshot-initial")
    let snapshot = try await sessionRequest(
      endpoint, first, path: snapshotPath, body: initial, method: "PUT")
    #expect(snapshot.1.statusCode == 200)
    #expect(
      try await sessionRequest(endpoint, first, path: snapshotPath, body: initial, method: "PUT").0
        == snapshot.0)
    let changed = try changedJSON(initial) { object in
      var projects = object["projects"] as! [[String: Any]]
      projects[0]["display_name"] = "Changed"
      object["projects"] = projects
    }
    #expect(
      try await sessionRequest(endpoint, first, path: snapshotPath, body: changed, method: "PUT").1
        .statusCode == 409)
    #expect(
      try await sessionRequest(endpoint, second, path: snapshotPath, body: initial, method: "PUT").1
        .statusCode == 403)
    #expect(
      try await sessionRequest(
        endpoint, second, path: "/v1/sessions/\(secondID)/snapshot", body: initial, method: "PUT"
      ).1.statusCode == 403)
    let events = try bridgeFixture("events-passed")
    #expect(
      try await sessionRequest(endpoint, second, path: eventsPath, body: events).1.statusCode == 403
    )
    let outOfOrder = try changedJSON(events) {
      $0["events"] = Array(($0["events"] as! [[String: Any]]).suffix(1))
    }
    let resync = try await sessionRequest(endpoint, first, path: eventsPath, body: outOfOrder)
    #expect(resync.1.statusCode == 409)
    #expect(try errorCode(resync.0) == "RESYNC_REQUIRED")
    let unknown = try changedJSON(events) { object in
      var values = object["events"] as! [[String: Any]]
      values[1]["type"] = "run.secret-path-or-token"
      object["events"] = values
    }
    let invalid = try await sessionRequest(endpoint, first, path: eventsPath, body: unknown)
    #expect(invalid.1.statusCode == 422)
    let error = try #require(responseObject(invalid.0)["error"] as? [String: Any])
    #expect((error["details"] as? [String: Any])?["event_index"] as? Int == 1)
    #expect(!String(decoding: invalid.0, as: UTF8.self).contains("secret-path-or-token"))
    let accepted = try await sessionRequest(endpoint, first, path: eventsPath, body: events)
    #expect(accepted.1.statusCode == 200)
    #expect((try responseObject(accepted.0)["accepted_event_ids"] as? [String])?.count == 2)
    let duplicate = try await sessionRequest(endpoint, first, path: eventsPath, body: events)
    #expect((try responseObject(duplicate.0)["duplicate_event_ids"] as? [String])?.count == 2)
    let altered = try changedJSON(events) { object in
      var values = object["events"] as! [[String: Any]]
      values[0]["occurred_at"] = "2026-10-18T03:10:00.0Z"
      object["events"] = values
    }
    let conflict = try await sessionRequest(endpoint, first, path: eventsPath, body: altered)
    #expect(conflict.1.statusCode == 409)
    #expect(try errorCode(conflict.0) == "EVENT_ID_CONFLICT")
    let state = try #require(await bridge.state())
    #expect(
      state.sessions.first(where: { $0.connectorID == first.connectorID })?.runs.values.first?
        .status == .passed)
    #expect(
      state.sessions.first(where: { $0.connectorID == second.connectorID })?.runs.isEmpty == true)
    try await bridge.stop()
  }

  @Test func actualTCPRestartAndRevocationInvalidateTheOldSessions() async throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let bridge = LoopbackBridge(
      appVersion: "test", discoveryDirectory: directory, vault: InMemoryTokenVault())
    let credential = try await bridge.createConnection()
    let second = try await bridge.createConnection()
    let endpoint = try await bridge.start()
    let key = UUID().uuidString
    let registered = try await sessionRequest(
      endpoint, credential, key: key, body: registrationBody())
    let oldID = try #require(responseObject(registered.0)["session_id"] as? String)
    try await bridge.stop()
    #expect(await bridge.state()?.stopped == true)
    let restarted = try await bridge.start()
    #expect(restarted.serverInstanceID != endpoint.serverInstanceID)
    let expired = try await sessionRequest(
      restarted, credential, path: "/v1/sessions/\(oldID)/heartbeat")
    #expect(expired.1.statusCode == 410)
    #expect(try errorCode(expired.0) == "SESSION_EXPIRED")
    let new = try await sessionRequest(restarted, credential, key: key, body: registrationBody())
    #expect(new.1.statusCode == 201)
    #expect(try responseObject(new.0)["session_id"] as? String != oldID)
    try await bridge.revokeConnection(credential.connectorID)
    for path in ["/v1/health", "/v1/sessions", "/v1/sessions/\(oldID)/events"] {
      let rejected = try await sessionRequest(
        restarted, credential, path: path, body: registrationBody())
      #expect(rejected.1.statusCode == 401)
      #expect(rejected.1.value(forHTTPHeaderField: "WWW-Authenticate") == "Bearer")
    }
    #expect(await bridge.state()?.sessions.first?.expired == true)
    #expect(try await request(restarted, token: second.token).1.statusCode == 200)
    try await bridge.stop()
  }

  @Test func actualTCPBodyRoutesEnforceMediaTypeHeaderMultiplicityAnd64KiB() async throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let bridge = LoopbackBridge(
      appVersion: "test", discoveryDirectory: directory, vault: InMemoryTokenVault())
    let credential = try await bridge.createConnection()
    let endpoint = try await bridge.start()
    let body = try registrationBody()
    for type in [nil, "text/plain", "application/json; charset=utf-16"] as [String?] {
      var headers = ["Idempotency-Key": UUID().uuidString]
      if let type { headers["Content-Type"] = type }
      let rejected = try await request(
        endpoint, token: credential.token, path: "/v1/sessions", method: "POST", headers: headers,
        body: body)
      #expect(rejected.1.statusCode == 415)
    }
    let malformed = try await sessionRequest(endpoint, credential, body: Data("{".utf8))
    #expect(malformed.1.statusCode == 400)
    #expect(try errorCode(malformed.0) == "INVALID_JSON")
    let unauthenticated = try await request(
      endpoint, path: "/v1/sessions", method: "POST", body: Data("{".utf8))
    #expect(unauthenticated.1.statusCode == 401)
    let rawBody = String(decoding: body, as: UTF8.self)
    for headers in [
      "Idempotency-Key: first\r\nIdempotency-Key: second\r\nContent-Type: application/json\r\n",
      "Idempotency-Key: first\r\nContent-Type: application/json\r\nContent-Type: text/plain\r\n",
    ] {
      let raw = try await rawExchange(
        port: endpoint.port,
        request:
          "POST /v1/sessions HTTP/1.1\r\nHost: 127.0.0.1:\(endpoint.port)\r\nAuthorization: Bearer \(credential.token)\r\n\(headers)Content-Length: \(body.count)\r\n\r\n\(rawBody)"
      )
      #expect(raw.response.hasPrefix(headers.contains("second") ? "HTTP/1.1 422" : "HTTP/1.1 415"))
      #expect(raw.closed)
    }
    let emptyPadding = try changedJSON(body) { $0["future_padding"] = "" }
    let boundary = try changedJSON(body) {
      $0["future_padding"] = String(repeating: "x", count: 65536 - emptyPadding.count)
    }
    #expect(boundary.count == 65536)
    #expect(try await sessionRequest(endpoint, credential, body: boundary).1.statusCode == 201)
    var oversized = boundary
    oversized.append(32)
    let rejected = try await sessionRequest(endpoint, credential, body: oversized)
    #expect(rejected.1.statusCode == 413)
    #expect(try errorCode(rejected.0) == "BODY_TOO_LARGE")
    try await bridge.stop()
  }

  @Test func actualTCPHeartbeatRestoresStaleSessionWithoutAResultTransition() async throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let clock = TestClock()
    let bridge = LoopbackBridge(
      appVersion: "test", discoveryDirectory: directory, vault: InMemoryTokenVault(),
      now: { clock.now })
    let credential = try await bridge.createConnection()
    let endpoint = try await bridge.start()
    let registered = try await sessionRequest(endpoint, credential, body: registrationBody())
    let id = try #require(responseObject(registered.0)["session_id"] as? String)
    #expect(
      try await sessionRequest(
        endpoint, credential, path: "/v1/sessions/\(id)/snapshot",
        body: bridgeFixture("snapshot-initial"), method: "PUT"
      ).1.statusCode == 200)
    let started = try changedJSON(bridgeFixture("events-passed")) {
      $0["events"] = Array(($0["events"] as! [[String: Any]]).prefix(1))
    }
    #expect(
      try await sessionRequest(
        endpoint, credential, path: "/v1/sessions/\(id)/events", body: started
      ).1.statusCode == 200)
    clock.advance(by: 45)
    let stale = try #require(await bridge.state()?.sessions.first)
    #expect(stale.stale)
    #expect(!stale.expired)
    #expect(stale.runs.values.first?.status == .running)
    #expect(
      try await sessionRequest(endpoint, credential, path: "/v1/sessions/\(id)/heartbeat").1
        .statusCode == 204)
    #expect(await bridge.state()?.sessions.first?.stale == false)
    #expect(await bridge.state()?.sessions.first?.runs.values.first?.status == .running)
    try await bridge.stop()
  }
}

extension SessionAPITests {
  @Test func simultaneousRetriesCommitRegistrationAndEventsExactlyOnce() async throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let bridge = LoopbackBridge(
      appVersion: "test", discoveryDirectory: directory, vault: InMemoryTokenVault())
    let credential = try await bridge.createConnection()
    let endpoint = try await bridge.start()
    let key = UUID().uuidString
    let body = try registrationBody()
    async let first = sessionRequest(endpoint, credential, key: key, body: body)
    async let second = sessionRequest(endpoint, credential, key: key, body: body)
    let registrations = try await [first, second]
    #expect(Set(registrations.map { $0.1.statusCode }) == [200, 201])
    #expect(registrations[0].0 == registrations[1].0)
    #expect(await bridge.state()?.sessions.count == 1)
    let id = try #require(responseObject(registrations[0].0)["session_id"] as? String)
    #expect(
      try await sessionRequest(
        endpoint, credential, path: "/v1/sessions/\(id)/snapshot",
        body: bridgeFixture("snapshot-initial"), method: "PUT"
      ).1.statusCode == 200)
    let events = try bridgeFixture("events-passed")
    async let original = sessionRequest(
      endpoint, credential, path: "/v1/sessions/\(id)/events", body: events)
    async let retry = sessionRequest(
      endpoint, credential, path: "/v1/sessions/\(id)/events", body: events)
    let responses = try await [original, retry]
    #expect(responses.allSatisfy { $0.1.statusCode == 200 })
    let accepted = try responses.map {
      (try responseObject($0.0)["accepted_event_ids"] as? [String])?.count ?? -1
    }
    let duplicate = try responses.map {
      (try responseObject($0.0)["duplicate_event_ids"] as? [String])?.count ?? -1
    }
    #expect(accepted.sorted() == [0, 2])
    #expect(duplicate.sorted() == [0, 2])
    #expect(await bridge.state()?.sessions.first?.runs.count == 1)
    try await bridge.stop()
  }
}

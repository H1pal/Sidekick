import Foundation
import SidekickCore

/// Every mutation, including ownership and idempotency commits, runs without suspension.
actor SessionStore {
  private struct Session {
    let clientID: UUID
    var reducer: RunReducer
    var lastHeartbeat: TimeInterval
    var expired = false
  }
  private struct RegistrationKey: Hashable {
    let connectorID: UUID
    let key: String
  }
  private struct Registration {
    let identity: Data
    let response: SessionRegistrationResponse
  }
  private struct RunOwner {
    let connectorID: UUID
    let projectID: UUID
    var sessionID: UUID
  }
  private let instanceID: UUID
  private let appVersion: String
  private let now: @Sendable () -> TimeInterval
  private var stopped = false
  private var revoked: Set<UUID> = []
  private var sessions: [UUID: Session] = [:]
  private var activeSessions: [UUID: UUID] = [:]
  private var registrations: [RegistrationKey: Registration] = [:]
  private var projectOwners: [UUID: UUID] = [:]
  private var runOwners: [UUID: RunOwner] = [:]
  private var latestAcceptedFinishByProject: [UUID: BridgeAcceptedFinish] = [:]

  init(instanceID: UUID, appVersion: String, now: @escaping @Sendable () -> TimeInterval) {
    self.instanceID = instanceID
    self.appVersion = appVersion
    self.now = now
  }

  func respond(to request: BridgeAPIRequest) -> BridgeAPIResponse {
    do {
      try Task.checkCancellation()
      guard !revoked.contains(request.connectorID) else {
        throw BridgeAPIError(401, "UNAUTHORIZED")
      }
      guard !stopped else { throw BridgeAPIError(410, "SESSION_EXPIRED") }
      if !request.body.isEmpty {
        // Raw NUL is invalid UTF-8 JSON. Reject it before Foundation can autodetect UTF-16/32.
        guard !request.body.contains(0), String(data: request.body, encoding: .utf8) != nil else {
          throw BridgeAPIError(400, "INVALID_JSON")
        }
        do {
          _ = try JSONSerialization.jsonObject(with: request.body, options: [.fragmentsAllowed])
        } catch { throw BridgeAPIError(400, "INVALID_JSON") }
      }
      if request.method == "GET", request.path == "/v1/health", request.body.isEmpty {
        return try response(
          200, Health(protocolVersion: 1, serverInstanceID: instanceID, appVersion: appVersion))
      }
      if request.method == "POST", request.path == "/v1/sessions" {
        try requireJSON(request)
        return try register(request)
      }
      let parts = request.path.split(separator: "/", omittingEmptySubsequences: false)
      if parts.count == 5, parts[0].isEmpty, parts[1] == "v1", parts[2] == "sessions",
        let id = UUID(uuidString: String(parts[3]))
      {
        switch (request.method, parts[4]) {
        case ("POST", "heartbeat"):
          guard request.body.isEmpty else { throw BridgeAPIError(422, "SCHEMA_VIOLATION") }
          var session = try requireSession(id, connectorID: request.connectorID)
          try Task.checkCancellation()
          session.lastHeartbeat = max(session.lastHeartbeat, now())
          sessions[id] = session
          return BridgeAPIResponse(status: 204, body: Data())
        case ("PUT", "snapshot"):
          try requireJSON(request)
          return try snapshot(
            decode(RunSnapshot.self, request.body), sessionID: id, connectorID: request.connectorID)
        case ("POST", "events"):
          try requireJSON(request)
          return try events(
            decode(RunEventBatch.self, request.body), sessionID: id,
            connectorID: request.connectorID)
        default: break
        }
      }
      // Preserve the initial bridge's distinction between malformed JSON and unexpected JSON bodies.
      throw BridgeAPIError(
        request.body.isEmpty ? 404 : 422, request.body.isEmpty ? "NOT_FOUND" : "SCHEMA_VIOLATION")
    } catch let error as RunContractError {
      return failure(
        BridgeAPIError(error.httpStatus, error.code.rawValue, eventIndex: error.eventIndex))
    } catch let error as BridgeAPIError {
      return failure(error)
    } catch is CancellationError {
      return failure(BridgeAPIError(410, "SESSION_EXPIRED"))
    } catch {
      return failure(BridgeAPIError(500, "INTERNAL_ERROR"))
    }
  }

  func state() -> BridgeState {
    let time = now()
    return BridgeState(
      serverInstanceID: instanceID, stopped: stopped,
      latestAcceptedFinishByProject: latestAcceptedFinishByProject,
      runOwnerSessionIDs: runOwners.mapValues(\.sessionID),
      sessions: sessions.map { id, session in
        BridgeSessionState(
          sessionID: id, connectorID: session.reducer.connectorID,
          clientInstanceID: session.clientID,
          expired: session.expired,
          stale: !session.expired && max(0, time - session.lastHeartbeat) >= 45,
          projects: session.reducer.projects, offlineProjectIDs: session.reducer.offlineProjectIDs,
          runs: session.reducer.runs)
      }.sorted { $0.sessionID.uuidString < $1.sessionID.uuidString })
  }

  func revoke(_ connectorID: UUID) {
    revoked.insert(connectorID)
    if let id = activeSessions.removeValue(forKey: connectorID) { expire(id) }
  }

  func stop() {
    stopped = true
    for id in sessions.keys { expire(id) }
    activeSessions.removeAll()
  }

  private func expire(_ id: UUID) {
    sessions[id]?.expired = true
    sessions[id]?.reducer.interruptRunningAfterRestart()
  }

  private func register(_ request: BridgeAPIRequest) throws -> BridgeAPIResponse {
    guard request.idempotencyKeys.count == 1, let key = request.idempotencyKeys.first,
      (1...120).contains(key.utf8.count), key.utf8.allSatisfy({ (33...126).contains($0) })
    else { throw BridgeAPIError(422, "SCHEMA_VIOLATION") }
    let payload = try decode(SessionRegistrationRequest.self, request.body)
    guard payload.protocolVersion == 1 else { throw BridgeAPIError(409, "PROTOCOL_MISMATCH") }
    guard validName(payload.pluginVersion), validName(payload.ideBuild),
      payload.capabilities.count <= 2,
      Set(payload.capabilities).count == payload.capabilities.count,
      payload.capabilities.allSatisfy({ ["junit_status", "open_run_result"].contains($0) })
    else { throw BridgeAPIError(422, "SCHEMA_VIOLATION") }
    let identity = try encode(payload)
    let registrationKey = RegistrationKey(connectorID: request.connectorID, key: key)
    if let previous = registrations[registrationKey] {
      guard previous.identity == identity else { throw BridgeAPIError(409, "IDEMPOTENCY_CONFLICT") }
      _ = try requireSession(previous.response.sessionID, connectorID: request.connectorID)
      return try response(200, previous.response)
    }
    let id = UUID()
    let result = SessionRegistrationResponse(
      sessionID: id, connectorID: request.connectorID, serverInstanceID: instanceID,
      heartbeatIntervalSeconds: 15, staleAfterSeconds: 45)
    let encoded = try response(201, result)
    try Task.checkCancellation()
    if let previous = activeSessions[request.connectorID] { expire(previous) }
    sessions[id] = Session(
      clientID: payload.clientInstanceID,
      reducer: RunReducer(sessionID: id, connectorID: request.connectorID), lastHeartbeat: now())
    activeSessions[request.connectorID] = id
    registrations[registrationKey] = Registration(identity: identity, response: result)
    return encoded
  }

  private func requireSession(_ id: UUID, connectorID: UUID) throws -> Session {
    guard let session = sessions[id] else { throw BridgeAPIError(410, "SESSION_EXPIRED") }
    guard session.reducer.connectorID == connectorID else {
      throw BridgeAPIError(403, "OWNERSHIP_DENIED")
    }
    guard !session.expired else { throw BridgeAPIError(410, "SESSION_EXPIRED") }
    return session
  }

  private func snapshot(_ snapshot: RunSnapshot, sessionID: UUID, connectorID: UUID) throws
    -> BridgeAPIResponse
  {
    var session = try requireSession(sessionID, connectorID: connectorID)
    for project in snapshot.projects {
      if let owner = projectOwners[project.projectID], owner != connectorID {
        throw BridgeAPIError(403, "OWNERSHIP_DENIED")
      }
    }
    for run in snapshot.runs {
      try requireRunOwner(run.runID, projectID: run.projectID, connectorID: connectorID)
    }
    let receipt = try session.reducer.apply(
      snapshot, sessionID: sessionID, connectorID: connectorID)
    let encoded = try response(200, receipt)
    try Task.checkCancellation()
    for project in snapshot.projects { projectOwners[project.projectID] = connectorID }
    for run in snapshot.runs {
      runOwners[run.runID] = RunOwner(
        connectorID: connectorID, projectID: run.projectID, sessionID: sessionID)
    }
    sessions[sessionID] = session
    return encoded
  }

  private func events(_ batch: RunEventBatch, sessionID: UUID, connectorID: UUID) throws
    -> BridgeAPIResponse
  {
    var session = try requireSession(sessionID, connectorID: connectorID)
    for (index, event) in batch.events.enumerated() {
      do {
        if let owner = projectOwners[event.projectID], owner != connectorID {
          throw BridgeAPIError(403, "OWNERSHIP_DENIED")
        }
        try requireRunOwner(event.runID, projectID: event.projectID, connectorID: connectorID)
        if let owner = runOwners[event.runID], owner.sessionID != sessionID {
          throw BridgeAPIError(409, "RESYNC_REQUIRED")
        }
      } catch let error as BridgeAPIError {
        throw BridgeAPIError(error.status, error.code, eventIndex: index)
      }
    }
    let receipt = try session.reducer.apply(batch, sessionID: sessionID, connectorID: connectorID)
    let encoded = try response(200, receipt)
    try Task.checkCancellation()
    var accepted = Set(receipt.acceptedEventIDs)
    for event in batch.events {
      runOwners[event.runID] = RunOwner(
        connectorID: connectorID, projectID: event.projectID, sessionID: sessionID)
      if accepted.remove(event.eventID) != nil, case .finished = event.data {
        latestAcceptedFinishByProject[event.projectID] = BridgeAcceptedFinish(
          runID: event.runID, eventID: event.eventID)
      }
    }
    sessions[sessionID] = session
    return encoded
  }

  private func requireRunOwner(_ id: UUID, projectID: UUID, connectorID: UUID) throws {
    if let owner = runOwners[id], owner.connectorID != connectorID || owner.projectID != projectID {
      throw BridgeAPIError(403, "OWNERSHIP_DENIED")
    }
  }

  private func validName(_ value: String) -> Bool {
    (1...120).contains(value.unicodeScalars.count)
      && !value.unicodeScalars.contains { $0.value < 32 || (127...159).contains($0.value) }
  }

  private func requireJSON(_ request: BridgeAPIRequest) throws {
    guard request.contentTypes.count == 1, let type = request.contentTypes.first else {
      throw BridgeAPIError(415, "UNSUPPORTED_MEDIA_TYPE")
    }
    let parts = type.lowercased().split(separator: ";", omittingEmptySubsequences: false)
      .map { $0.trimmingCharacters(in: .whitespaces) }
    guard parts.first == "application/json", parts.count <= 2,
      parts.count == 1 || parts[1] == "charset=utf-8" || parts[1] == "charset=\"utf-8\""
    else { throw BridgeAPIError(415, "UNSUPPORTED_MEDIA_TYPE") }
  }

  private func decode<T: Decodable>(_ type: T.Type, _ data: Data) throws -> T {
    do { return try JSONDecoder().decode(type, from: data) } catch {
      let path: [any CodingKey]
      switch error {
      case DecodingError.dataCorrupted(let context), DecodingError.keyNotFound(_, let context),
        DecodingError.typeMismatch(_, let context), DecodingError.valueNotFound(_, let context):
        path = context.codingPath
      default: path = []
      }
      let index = path.first?.stringValue == "events" ? path.dropFirst().first?.intValue : nil
      throw BridgeAPIError(422, "SCHEMA_VIOLATION", eventIndex: index)
    }
  }

  private func encode<T: Encodable>(_ payload: T) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    return try encoder.encode(payload)
  }

  private func response<T: Encodable>(_ status: Int, _ payload: T) throws -> BridgeAPIResponse {
    BridgeAPIResponse(status: status, body: try encode(payload))
  }

  private func failure(_ error: BridgeAPIError) -> BridgeAPIResponse {
    let payload = BridgeErrorEnvelope(
      error: .init(
        code: error.code, message: error.code, requestID: UUID(),
        details: error.eventIndex.map { .init(eventIndex: $0) }))
    return BridgeAPIResponse(status: error.status, body: (try? encode(payload)) ?? Data())
  }
}

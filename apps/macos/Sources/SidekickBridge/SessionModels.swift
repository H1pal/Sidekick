import Foundation
import SidekickCore

struct SessionRegistrationRequest: Codable, Sendable {
  let clientInstanceID: UUID
  let pluginVersion: String
  let ideBuild: String
  let protocolVersion: Int
  let capabilities: [String]

  enum CodingKeys: String, CodingKey {
    case clientInstanceID = "client_instance_id"
    case pluginVersion = "plugin_version"
    case ideBuild = "ide_build"
    case protocolVersion = "protocol_version"
    case capabilities
  }
}

struct SessionRegistrationResponse: Codable, Equatable, Sendable {
  let sessionID: UUID
  let connectorID: UUID
  let serverInstanceID: UUID
  let heartbeatIntervalSeconds: Int
  let staleAfterSeconds: Int

  enum CodingKeys: String, CodingKey {
    case sessionID = "session_id"
    case connectorID = "connector_id"
    case serverInstanceID = "server_instance_id"
    case heartbeatIntervalSeconds = "heartbeat_interval_seconds"
    case staleAfterSeconds = "stale_after_seconds"
  }
}

struct Health: Codable, Sendable {
  let protocolVersion: Int
  let serverInstanceID: UUID
  let appVersion: String

  enum CodingKeys: String, CodingKey {
    case protocolVersion = "protocol_version"
    case serverInstanceID = "server_instance_id"
    case appVersion = "app_version"
  }
}

/// Immutable values for a future UI consumer; credentials and raw request bodies are excluded.
public struct BridgeSessionState: Sendable {
  public let sessionID: UUID
  public let connectorID: UUID
  public let clientInstanceID: UUID
  public let expired: Bool
  public let stale: Bool
  public let projects: [UUID: RunProject]
  public let offlineProjectIDs: Set<UUID>
  public let runs: [UUID: RunRecord]
}

public struct BridgeAcceptedFinish: Sendable {
  public let runID: UUID
  public let eventID: UUID
}

public struct BridgeState: Sendable {
  public let serverInstanceID: UUID
  public let stopped: Bool
  public let latestAcceptedFinishByProject: [UUID: BridgeAcceptedFinish]
  /// The exact session whose reducer holds each authoritative run record.
  public let runOwnerSessionIDs: [UUID: UUID]
  public let sessions: [BridgeSessionState]
}

struct BridgeAPIRequest: Sendable {
  let connectorID: UUID
  let method: String
  let path: String
  let idempotencyKeys: [String]
  let contentTypes: [String]
  let body: Data
}

struct BridgeAPIResponse: Sendable {
  let status: Int
  let body: Data
}

struct BridgeAPIError: Error {
  let status: Int
  let code: String
  let eventIndex: Int?

  init(_ status: Int, _ code: String, eventIndex: Int? = nil) {
    self.status = status
    self.code = code
    self.eventIndex = eventIndex
  }
}

struct BridgeErrorEnvelope: Encodable {
  struct Detail: Encodable {
    let eventIndex: Int
    enum CodingKeys: String, CodingKey { case eventIndex = "event_index" }
  }
  struct Payload: Encodable {
    let code: String
    let message: String
    let requestID: UUID
    let details: Detail?
    enum CodingKeys: String, CodingKey {
      case code, message, details
      case requestID = "request_id"
    }
  }
  let error: Payload
}

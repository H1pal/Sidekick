import Foundation

public enum RunStatus: String, Codable, Sendable {
  case running, passed, failed, cancelled, unknown, interrupted
}

public enum RunReason: String, Codable, Sendable {
  case testFailure = "test_failure"
  case processError = "process_error"
  case userCancel = "user_cancel"
  case noTests = "no_tests"
  case incompleteResults = "incomplete_results"
}

public struct RunCounts: Codable, Equatable, Sendable {
  public var passed: Int
  public var failed: Int
  public var skipped: Int
  public var total: Int

  public init(passed: Int, failed: Int, skipped: Int, total: Int) {
    self.passed = passed
    self.failed = failed
    self.skipped = skipped
    self.total = total
  }
}

public struct RunProject: Codable, Equatable, Sendable {
  public var projectID: UUID
  public var displayName: String

  public init(projectID: UUID, displayName: String) {
    self.projectID = projectID
    self.displayName = displayName
  }

  enum CodingKeys: String, CodingKey {
    case projectID = "project_id"
    case displayName = "display_name"
  }
}

public struct RunStartedData: Codable, Equatable, Sendable {
  public var displayName: String
  public var runner: String
  public var startedAt: String

  public init(displayName: String, runner: String = "idea_junit", startedAt: String) {
    self.displayName = displayName
    self.runner = runner
    self.startedAt = startedAt
  }

  enum CodingKeys: String, CodingKey {
    case displayName = "display_name"
    case runner
    case startedAt = "started_at"
  }
}

public struct RunFinishedData: Codable, Equatable, Sendable {
  public var status: RunStatus
  public var finishedAt: String
  public var counts: RunCounts?
  public var reason: RunReason?

  public init(status: RunStatus, finishedAt: String, counts: RunCounts?, reason: RunReason?) {
    self.status = status
    self.finishedAt = finishedAt
    self.counts = counts
    self.reason = reason
  }

  enum CodingKeys: String, CodingKey {
    case status, counts, reason
    case finishedAt = "finished_at"
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    status = try container.decode(RunStatus.self, forKey: .status)
    finishedAt = try container.decode(String.self, forKey: .finishedAt)
    counts = try container.decode(RunCounts?.self, forKey: .counts)
    reason = try container.decode(RunReason?.self, forKey: .reason)
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(status, forKey: .status)
    try container.encode(finishedAt, forKey: .finishedAt)
    try container.encode(counts, forKey: .counts)
    try container.encode(reason, forKey: .reason)
  }
}

public enum RunEventData: Equatable, Sendable {
  case started(RunStartedData)
  case finished(RunFinishedData)
}

public struct RunEvent: Codable, Equatable, Sendable {
  public var eventID: UUID
  public var runID: UUID
  public var projectID: UUID
  public var sequence: Int
  public var occurredAt: String
  public var data: RunEventData

  public init(
    eventID: UUID, runID: UUID, projectID: UUID, sequence: Int,
    occurredAt: String, data: RunEventData
  ) {
    self.eventID = eventID
    self.runID = runID
    self.projectID = projectID
    self.sequence = sequence
    self.occurredAt = occurredAt
    self.data = data
  }

  enum CodingKeys: String, CodingKey {
    case eventID = "event_id"
    case runID = "run_id"
    case projectID = "project_id"
    case occurredAt = "occurred_at"
    case sequence, type, data
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    eventID = try container.decode(UUID.self, forKey: .eventID)
    runID = try container.decode(UUID.self, forKey: .runID)
    projectID = try container.decode(UUID.self, forKey: .projectID)
    sequence = try container.decode(Int.self, forKey: .sequence)
    occurredAt = try container.decode(String.self, forKey: .occurredAt)
    let type = try container.decode(String.self, forKey: .type)
    switch type {
    case "run.started": data = .started(try container.decode(RunStartedData.self, forKey: .data))
    case "run.finished": data = .finished(try container.decode(RunFinishedData.self, forKey: .data))
    default:
      throw DecodingError.dataCorruptedError(
        forKey: .type, in: container,
        debugDescription: "Unsupported event type")
    }
  }

  public func encode(to encoder: any Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(eventID, forKey: .eventID)
    try container.encode(runID, forKey: .runID)
    try container.encode(projectID, forKey: .projectID)
    try container.encode(sequence, forKey: .sequence)
    try container.encode(occurredAt, forKey: .occurredAt)
    switch data {
    case .started(let value):
      try container.encode("run.started", forKey: .type)
      try container.encode(value, forKey: .data)
    case .finished(let value):
      try container.encode("run.finished", forKey: .type)
      try container.encode(value, forKey: .data)
    }
  }
}

public struct RunEventBatch: Codable, Equatable, Sendable {
  public var events: [RunEvent]
  public init(events: [RunEvent]) { self.events = events }
}

public struct RunSnapshotEntry: Codable, Equatable, Sendable {
  public var runID: UUID
  public var projectID: UUID
  public var displayName: String
  public var sequence: Int
  public var status: RunStatus
  public var startedAt: String
  public var finishedAt: String?
  public var counts: RunCounts?

  public init(
    runID: UUID, projectID: UUID, displayName: String, sequence: Int,
    status: RunStatus, startedAt: String, finishedAt: String? = nil, counts: RunCounts? = nil
  ) {
    self.runID = runID
    self.projectID = projectID
    self.displayName = displayName
    self.sequence = sequence
    self.status = status
    self.startedAt = startedAt
    self.finishedAt = finishedAt
    self.counts = counts
  }

  enum CodingKeys: String, CodingKey {
    case runID = "run_id"
    case projectID = "project_id"
    case displayName = "display_name"
    case startedAt = "started_at"
    case finishedAt = "finished_at"
    case sequence, status, counts
  }
}

public struct RunSnapshot: Codable, Equatable, Sendable {
  public var snapshotID: UUID
  public var projects: [RunProject]
  public var runs: [RunSnapshotEntry]

  public init(snapshotID: UUID, projects: [RunProject], runs: [RunSnapshotEntry]) {
    self.snapshotID = snapshotID
    self.projects = projects
    self.runs = runs
  }

  enum CodingKeys: String, CodingKey {
    case snapshotID = "snapshot_id"
    case projects, runs
  }
}

public struct RunRecord: Equatable, Sendable {
  public let runID: UUID
  public let projectID: UUID
  public let sessionID: UUID
  public var displayName: String
  public var status: RunStatus
  public var sequence: Int
  public var startedAt: String
  public var finishedAt: String?
  public var counts: RunCounts?
  public var reason: RunReason?
}

public struct RunEventReceipt: Codable, Equatable, Sendable {
  public var acceptedEventIDs: [UUID] = []
  public var duplicateEventIDs: [UUID] = []
  public var ignoredEventIDs: [UUID] = []

  enum CodingKeys: String, CodingKey {
    case acceptedEventIDs = "accepted_event_ids"
    case duplicateEventIDs = "duplicate_event_ids"
    case ignoredEventIDs = "ignored_event_ids"
  }
}

public struct RunSnapshotReceipt: Codable, Equatable, Sendable {
  public var acceptedRunIDs: [UUID] = []
  public var ignoredRunIDs: [UUID] = []

  enum CodingKeys: String, CodingKey {
    case acceptedRunIDs = "accepted_run_ids"
    case ignoredRunIDs = "ignored_run_ids"
  }
}

public struct RunProjectSummary: Equatable, Sendable {
  public var runningCount: Int
  public var failedRunIDs: [UUID]
}

public struct RunContractError: Error, Equatable, Sendable {
  public enum Code: String, Codable, Sendable {
    case validationFailed = "VALIDATION_FAILED"
    case ownershipDenied = "OWNERSHIP_DENIED"
    case eventIDConflict = "EVENT_ID_CONFLICT"
    case snapshotIDConflict = "SNAPSHOT_ID_CONFLICT"
    case sequenceConflict = "SEQUENCE_CONFLICT"
    case resyncRequired = "RESYNC_REQUIRED"
  }

  public let code: Code
  public let eventIndex: Int?
  public var httpStatus: Int {
    switch code {
    case .validationFailed: 422
    case .ownershipDenied: 403
    default: 409
    }
  }

  public init(_ code: Code, eventIndex: Int? = nil) {
    self.code = code
    self.eventIndex = eventIndex
  }
}

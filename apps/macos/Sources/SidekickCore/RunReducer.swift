import Foundation

/// State for exactly one connector-owned session. The bridge serializes mutations,
/// authenticates the caller, and creates a new instance when a session expires.
public struct RunReducer: Sendable {
  public let sessionID: UUID
  public let connectorID: UUID
  public private(set) var projects: [UUID: RunProject] = [:]
  public private(set) var runs: [UUID: RunRecord] = [:]
  public private(set) var offlineProjectIDs: Set<UUID> = []
  private var eventsByID: [UUID: RunEvent] = [:]
  private var snapshotsByID: [UUID: RunSnapshot] = [:]
  private var snapshotReceipts: [UUID: RunSnapshotReceipt] = [:]

  public init(sessionID: UUID, connectorID: UUID) {
    self.sessionID = sessionID
    self.connectorID = connectorID
  }

  /// Value-copy staging keeps both state and deduplication records atomic.
  public mutating func apply(
    _ batch: RunEventBatch, sessionID: UUID, connectorID: UUID
  ) throws -> RunEventReceipt {
    try requireOwnership(sessionID: sessionID, connectorID: connectorID)
    guard batch.events.count <= 50 else { throw RunContractError(.validationFailed) }
    var staged = self
    var receipt = RunEventReceipt()
    for (index, event) in batch.events.enumerated() {
      do {
        try staged.applyEvent(event, receipt: &receipt)
      } catch let error as RunContractError {
        throw RunContractError(error.code, eventIndex: index)
      }
    }
    self = staged
    return receipt
  }

  public mutating func apply(
    _ snapshot: RunSnapshot, sessionID: UUID, connectorID: UUID
  ) throws -> RunSnapshotReceipt {
    try requireOwnership(sessionID: sessionID, connectorID: connectorID)
    if let previous = snapshotsByID[snapshot.snapshotID] {
      guard try encodedIdentity(previous) == encodedIdentity(snapshot) else {
        throw RunContractError(.snapshotIDConflict)
      }
      return snapshotReceipts[snapshot.snapshotID]!
    }
    try validate(snapshot)
    var staged = self
    let incomingProjects = Set(snapshot.projects.map(\.projectID))
    staged.offlineProjectIDs = Set(projects.keys).subtracting(incomingProjects)
    for project in snapshot.projects { staged.projects[project.projectID] = project }
    var receipt = RunSnapshotReceipt()
    for entry in snapshot.runs {
      if let stored = staged.runs[entry.runID] {
        guard stored.projectID == entry.projectID else { throw RunContractError(.ownershipDenied) }
        guard entry.sequence > stored.sequence else {
          receipt.ignoredRunIDs.append(entry.runID)
          continue
        }
        if stored.status != .running && entry.status == .running {
          throw RunContractError(.resyncRequired)
        }
      }
      staged.runs[entry.runID] = RunRecord(
        runID: entry.runID, projectID: entry.projectID, sessionID: sessionID,
        displayName: entry.displayName, status: entry.status, sequence: entry.sequence,
        startedAt: entry.startedAt, finishedAt: entry.finishedAt, counts: entry.counts, reason: nil)
      receipt.acceptedRunIDs.append(entry.runID)
    }
    let incomingRuns = Set(snapshot.runs.map(\.runID))
    for (id, record) in staged.runs where record.status == .running && !incomingRuns.contains(id) {
      staged.runs[id]?.status = .interrupted
    }
    staged.snapshotsByID[snapshot.snapshotID] = snapshot
    staged.snapshotReceipts[snapshot.snapshotID] = receipt
    self = staged
    return receipt
  }

  /// Keep interrupted history in the old session; restore from a new session's snapshot.
  public mutating func interruptRunningAfterRestart() {
    for (id, record) in runs where record.status == .running { runs[id]?.status = .interrupted }
  }

  public func summary(for projectID: UUID) -> RunProjectSummary {
    let selected = runs.values.filter { $0.projectID == projectID }
    return RunProjectSummary(
      runningCount: selected.filter { $0.status == .running }.count,
      failedRunIDs: selected.filter { $0.status == .failed }.map(\.runID)
        .sorted { $0.uuidString < $1.uuidString })
  }

  private func requireOwnership(sessionID: UUID, connectorID: UUID) throws {
    guard self.sessionID == sessionID && self.connectorID == connectorID else {
      throw RunContractError(.ownershipDenied)
    }
  }

  private mutating func applyEvent(_ event: RunEvent, receipt: inout RunEventReceipt) throws {
    if let previous = eventsByID[event.eventID] {
      guard try encodedIdentity(previous) == encodedIdentity(event) else {
        throw RunContractError(.eventIDConflict)
      }
      receipt.duplicateEventIDs.append(event.eventID)
      return
    }
    try validate(event)
    guard projects[event.projectID] != nil else { throw RunContractError(.ownershipDenied) }
    if let stored = runs[event.runID] {
      guard stored.projectID == event.projectID else { throw RunContractError(.ownershipDenied) }
      if event.sequence < stored.sequence {
        eventsByID[event.eventID] = event
        receipt.ignoredEventIDs.append(event.eventID)
        return
      }
      guard event.sequence != stored.sequence else { throw RunContractError(.sequenceConflict) }
      guard event.sequence - stored.sequence == 1 else { throw RunContractError(.resyncRequired) }
      guard stored.status == .running else { throw RunContractError(.resyncRequired) }
    }
    switch event.data {
    case .started(let data):
      guard runs[event.runID] == nil else { throw RunContractError(.resyncRequired) }
      runs[event.runID] = RunRecord(
        runID: event.runID, projectID: event.projectID, sessionID: sessionID,
        displayName: data.displayName, status: .running, sequence: event.sequence,
        startedAt: data.startedAt, finishedAt: nil, counts: nil, reason: nil)
    case .finished(let data):
      guard var stored = runs[event.runID] else { throw RunContractError(.resyncRequired) }
      stored.status = data.status
      stored.sequence = event.sequence
      stored.finishedAt = data.finishedAt
      stored.counts = data.counts
      stored.reason = data.reason
      runs[event.runID] = stored
    }
    eventsByID[event.eventID] = event
    receipt.acceptedEventIDs.append(event.eventID)
  }

  /// Compare known payload fields without Swift String's canonical Unicode equivalence.
  private func encodedIdentity<T: Encodable>(_ payload: T) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    return try encoder.encode(payload)
  }

  private func validate(_ event: RunEvent) throws {
    guard event.sequence >= 1 && validTimestamp(event.occurredAt) else {
      throw RunContractError(.validationFailed)
    }
    switch event.data {
    case .started(let data):
      guard
        event.sequence == 1 && validName(data.displayName) && data.runner == "idea_junit"
          && validTimestamp(data.startedAt)
      else { throw RunContractError(.validationFailed) }
    case .finished(let data):
      guard
        [.passed, .failed, .cancelled, .unknown].contains(data.status)
          && validTimestamp(data.finishedAt)
      else { throw RunContractError(.validationFailed) }
      try validateCounts(data.counts, status: data.status)
    }
  }

  private func validate(_ snapshot: RunSnapshot) throws {
    guard
      snapshot.projects.count <= 20 && snapshot.runs.count <= 200
        && Set(snapshot.projects.map(\.projectID)).count == snapshot.projects.count
        && Set(snapshot.runs.map(\.runID)).count == snapshot.runs.count
        && snapshot.projects.allSatisfy({ validName($0.displayName) })
    else { throw RunContractError(.validationFailed) }
    let projectIDs = Set(snapshot.projects.map(\.projectID))
    for entry in snapshot.runs {
      guard
        entry.sequence >= 1 && validName(entry.displayName) && validTimestamp(entry.startedAt)
          && entry.status != .interrupted
      else { throw RunContractError(.validationFailed) }
      guard projectIDs.contains(entry.projectID) else { throw RunContractError(.ownershipDenied) }
      if entry.status == .running {
        guard entry.finishedAt == nil else { throw RunContractError(.validationFailed) }
      } else {
        guard let finishedAt = entry.finishedAt, validTimestamp(finishedAt) else {
          throw RunContractError(.validationFailed)
        }
      }
      try validateCounts(entry.counts, status: entry.status)
    }
  }

  private func validateCounts(_ counts: RunCounts?, status: RunStatus) throws {
    if let counts {
      let first = counts.passed.addingReportingOverflow(counts.failed)
      let sum = first.partialValue.addingReportingOverflow(counts.skipped)
      guard
        counts.passed >= 0 && counts.failed >= 0 && counts.skipped >= 0 && counts.total >= 0
          && !first.overflow && !sum.overflow && sum.partialValue == counts.total
      else { throw RunContractError(.validationFailed) }
    }
    if status == .passed {
      guard let counts, counts.failed == 0 && counts.passed >= 1 else {
        throw RunContractError(.validationFailed)
      }
    }
  }

  private func validName(_ value: String) -> Bool {
    (1...120).contains(value.unicodeScalars.count)
      && !value.unicodeScalars.contains(where: { $0.value < 32 || (127...159).contains($0.value) })
  }

  /// UTC Z timestamps use the proleptic Gregorian calendar and preserve fractional text.
  private func validTimestamp(_ value: String) -> Bool {
    guard
      value.range(
        of: #"\A[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]+)?Z\z"#,
        options: .regularExpression) != nil
    else { return false }
    // Only the fixed-width ASCII calendar fields become integers. Fractions remain opaque.
    let fields = value.prefix(19).split { $0 == "-" || $0 == "T" || $0 == ":" }
      .compactMap { Int($0) }
    guard fields.count == 6 else { return false }
    let year = fields[0]
    let month = fields[1]
    let day = fields[2]
    guard
      (1...9999).contains(year) && (1...12).contains(month)
        && (0...23).contains(fields[3]) && (0...59).contains(fields[4])
        && (0...59).contains(fields[5])
    else { return false }
    // Date formatters can use a historical Julian/Gregorian cutover; the wire contract does not.
    let leapYear = year.isMultiple(of: 4) && (!year.isMultiple(of: 100) || year.isMultiple(of: 400))
    let monthLengths = [31, leapYear ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
    return (1...monthLengths[month - 1]).contains(day)
  }
}

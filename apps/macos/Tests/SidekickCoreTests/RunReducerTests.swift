import Foundation
import Testing

@testable import SidekickCore

private let sessionID = UUID(uuidString: "60000000-0000-4000-8000-000000000001")!
private let connectorID = UUID(uuidString: "70000000-0000-4000-8000-000000000001")!
private let projectID = UUID(uuidString: "30000000-0000-4000-8000-000000000001")!
private let otherProjectID = UUID(uuidString: "30000000-0000-4000-8000-000000000002")!
private let runID = UUID(uuidString: "20000000-0000-4000-8000-000000000001")!
private let timestamp = "2026-10-18T03:10:00Z"

private func fixture<T: Decodable>(_ name: String, as type: T.Type = T.self) throws -> T {
  let root = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()
  return try JSONDecoder().decode(
    type, from: Data(contentsOf: root.appendingPathComponent("contracts/fixtures/\(name).json")))
}

private func reducer() throws -> RunReducer {
  var result = RunReducer(sessionID: sessionID, connectorID: connectorID)
  let snapshot: RunSnapshot = try fixture("snapshot-initial")
  _ = try result.apply(snapshot, sessionID: sessionID, connectorID: connectorID)
  return result
}

private func apply(_ events: [RunEvent], to reducer: inout RunReducer) throws -> RunEventReceipt {
  try reducer.apply(RunEventBatch(events: events), sessionID: sessionID, connectorID: connectorID)
}

private func snapshotEntry(
  status: RunStatus = .running, sequence: Int = 1,
  project: UUID = projectID
) -> RunSnapshotEntry {
  RunSnapshotEntry(
    runID: runID, projectID: project, displayName: "ExampleTest", sequence: sequence,
    status: status, startedAt: timestamp,
    finishedAt: status == .running ? nil : timestamp,
    counts: status == .passed ? RunCounts(passed: 1, failed: 0, skipped: 0, total: 1) : nil)
}

private func expectError(
  _ code: RunContractError.Code, index: Int? = nil,
  _ action: () throws -> Void
) {
  #expect(throws: RunContractError(code, eventIndex: index), performing: action)
}

@Test(arguments: ["passed", "failed", "process-error", "cancelled", "no-tests", "incomplete"])
func sharedFixturesPreserveSixJUnitOutcomes(_ name: String) throws {
  var state = try reducer()
  let batch: RunEventBatch = try fixture("events-\(name)")
  let receipt = try apply(batch.events, to: &state)
  #expect(receipt.acceptedEventIDs == batch.events.map(\.eventID))
  let expected: [String: RunStatus] = [
    "passed": .passed, "failed": .failed, "process-error": .failed,
    "cancelled": .cancelled, "no-tests": .unknown, "incomplete": .unknown,
  ]
  #expect(state.runs[runID]?.status == expected[name])
  #expect(state.runs[runID]?.sequence == 2)
  #expect(state.runs[runID]?.sessionID == sessionID)
  let encoded = try JSONEncoder().encode(batch)
  #expect(try JSONDecoder().decode(RunEventBatch.self, from: encoded) == batch)
}

@Test func duplicateEventsDoNotCreateOrReplayRuns() throws {
  var state = try reducer()
  let batch: RunEventBatch = try fixture("events-passed")
  _ = try apply(batch.events, to: &state)
  let repeated = try apply(batch.events, to: &state)
  #expect(repeated.duplicateEventIDs == batch.events.map(\.eventID))
  #expect(repeated.acceptedEventIDs.isEmpty)
  #expect(state.runs.count == 1)
}

@Test func eventIDWithChangedPayloadConflicts() throws {
  var state = try reducer()
  var batch: RunEventBatch = try fixture("events-passed")
  _ = try apply(batch.events, to: &state)
  batch.events[0].occurredAt = "2026-10-18T03:10:02Z"
  expectError(.eventIDConflict, index: 0) { _ = try apply([batch.events[0]], to: &state) }
  #expect(state.runs[runID]?.status == .passed)
}

@Test func lowerSequenceIsIgnoredAndCannotRollBackFinishedRun() throws {
  var state = try reducer()
  var batch: RunEventBatch = try fixture("events-passed")
  _ = try apply(batch.events, to: &state)
  batch.events[0].eventID = UUID()
  let receipt = try apply([batch.events[0]], to: &state)
  #expect(receipt.ignoredEventIDs == [batch.events[0].eventID])
  #expect(state.runs[runID]?.status == .passed)
}

@Test func differentEventIDAtSameSequenceConflicts() throws {
  var state = try reducer()
  var batch: RunEventBatch = try fixture("events-passed")
  _ = try apply([batch.events[0]], to: &state)
  batch.events[0].eventID = UUID()
  expectError(.sequenceConflict, index: 0) { _ = try apply([batch.events[0]], to: &state) }
}

@Test func missingStartAndSequenceGapRequireResync() throws {
  var state = try reducer()
  var batch: RunEventBatch = try fixture("events-passed")
  expectError(.resyncRequired, index: 0) { _ = try apply([batch.events[1]], to: &state) }
  _ = try apply([batch.events[0]], to: &state)
  batch.events[1].sequence = 3
  expectError(.resyncRequired, index: 0) { _ = try apply([batch.events[1]], to: &state) }
  #expect(state.runs[runID]?.status == .running)
}

@Test func invalidLastEventRollsBackWholeBatchAndDedupeLedger() throws {
  var state = try reducer()
  var batch: RunEventBatch = try fixture("events-passed")
  batch.events[1].data = .finished(
    RunFinishedData(status: .passed, finishedAt: timestamp, counts: nil, reason: nil))
  expectError(.validationFailed, index: 1) { _ = try apply(batch.events, to: &state) }
  #expect(state.runs.isEmpty)
  let valid: RunEventBatch = try fixture("events-passed")
  #expect(try apply(valid.events, to: &state).acceptedEventIDs.count == 2)
}

@Test(arguments: [
  RunCounts(passed: -1, failed: 0, skipped: 0, total: -1),
  RunCounts(passed: 1, failed: 0, skipped: 0, total: 2),
  RunCounts(passed: 0, failed: 0, skipped: 0, total: 0),
  RunCounts(passed: 1, failed: 1, skipped: 0, total: 2),
  RunCounts(passed: Int.max, failed: 0, skipped: 1, total: Int.max),
])
func invalidSuccessCountsAreRejected(_ counts: RunCounts) throws {
  var state = try reducer()
  var batch: RunEventBatch = try fixture("events-passed")
  batch.events[1].data = .finished(
    RunFinishedData(status: .passed, finishedAt: timestamp, counts: counts, reason: nil))
  expectError(.validationFailed, index: 1) { _ = try apply(batch.events, to: &state) }
  #expect(state.runs.isEmpty)
}

@Test func sessionConnectorAndProjectOwnershipAreEnforced() throws {
  var state = try reducer()
  var batch: RunEventBatch = try fixture("events-passed")
  expectError(.ownershipDenied) {
    _ = try state.apply(batch, sessionID: UUID(), connectorID: connectorID)
  }
  expectError(.ownershipDenied) {
    _ = try state.apply(batch, sessionID: sessionID, connectorID: UUID())
  }
  _ = try apply([batch.events[0]], to: &state)
  batch.events[1].projectID = otherProjectID
  expectError(.ownershipDenied, index: 0) { _ = try apply([batch.events[1]], to: &state) }
  batch.events[0].eventID = UUID()
  batch.events[0].runID = UUID()
  batch.events[0].projectID = UUID()
  expectError(.ownershipDenied, index: 0) { _ = try apply([batch.events[0]], to: &state) }
  #expect(state.runs.count == 1)
}

@Test func projectSummaryKeepsFailureWhileAnotherRunIsRunning() throws {
  var state = try reducer()
  let failed: RunEventBatch = try fixture("events-failed")
  _ = try apply(failed.events, to: &state)
  var running = failed.events[0]
  running.runID = UUID()
  running.eventID = UUID()
  _ = try apply([running], to: &state)
  #expect(state.summary(for: projectID).runningCount == 1)
  #expect(state.summary(for: projectID).failedRunIDs == [runID])
  #expect(state.summary(for: otherProjectID).runningCount == 0)
  #expect(state.summary(for: otherProjectID).failedRunIDs.isEmpty)
}

@Test func snapshotIDsAreIdempotentButChangedBodiesConflict() throws {
  var state = try reducer()
  var snapshot = RunSnapshot(
    snapshotID: UUID(), projects: Array(state.projects.values), runs: [snapshotEntry()])
  let first = try state.apply(snapshot, sessionID: sessionID, connectorID: connectorID)
  #expect(first.acceptedRunIDs == [runID])
  #expect(try state.apply(snapshot, sessionID: sessionID, connectorID: connectorID) == first)
  snapshot.runs.removeAll()
  expectError(.snapshotIDConflict) {
    _ = try state.apply(snapshot, sessionID: sessionID, connectorID: connectorID)
  }
  #expect(state.runs[runID]?.status == .running)
}

@Test func snapshotOlderSequencePreservesNewerEventAndMissingRunningBecomesInterrupted() throws {
  var state = try reducer()
  let batch: RunEventBatch = try fixture("events-passed")
  _ = try apply(batch.events, to: &state)
  let stale = RunSnapshot(
    snapshotID: UUID(), projects: Array(state.projects.values), runs: [snapshotEntry()])
  #expect(
    try state.apply(stale, sessionID: sessionID, connectorID: connectorID).ignoredRunIDs == [runID])
  #expect(state.runs[runID]?.status == .passed)
  var running = batch.events[0]
  running.runID = UUID()
  running.eventID = UUID()
  _ = try apply([running], to: &state)
  let missing = RunSnapshot(snapshotID: UUID(), projects: [], runs: [])
  _ = try state.apply(missing, sessionID: sessionID, connectorID: connectorID)
  #expect(state.runs[running.runID]?.status == .interrupted)
  #expect(state.runs[runID]?.status == .passed)
  #expect(state.projects.count == 2)
  #expect(state.offlineProjectIDs == [projectID, otherProjectID])
}

@Test func snapshotCannotMoveExistingRunToAnotherProject() throws {
  var state = try reducer()
  let batch: RunEventBatch = try fixture("events-passed")
  _ = try apply([batch.events[0]], to: &state)
  let snapshot = RunSnapshot(
    snapshotID: UUID(), projects: Array(state.projects.values),
    runs: [snapshotEntry(sequence: 2, project: otherProjectID)])
  expectError(.ownershipDenied) {
    _ = try state.apply(snapshot, sessionID: sessionID, connectorID: connectorID)
  }
  #expect(state.runs[runID]?.projectID == projectID)
}

@Test func invalidSnapshotRollsBackProjectsRunsAndSnapshotLedger() throws {
  var state = try reducer()
  var invalid = snapshotEntry()
  invalid.runID = UUID()
  invalid.sequence = 0
  let snapshotID = UUID()
  let projects = [RunProject(projectID: UUID(), displayName: "New project")]
  let snapshot = RunSnapshot(snapshotID: snapshotID, projects: projects, runs: [invalid])
  expectError(.validationFailed) {
    _ = try state.apply(snapshot, sessionID: sessionID, connectorID: connectorID)
  }
  #expect(state.projects.count == 2)
  let valid = RunSnapshot(
    snapshotID: snapshotID, projects: Array(state.projects.values), runs: [snapshotEntry()])
  #expect(
    try state.apply(valid, sessionID: sessionID, connectorID: connectorID).acceptedRunIDs == [runID]
  )
}

@Test func restartOnlyInterruptsRunningAndNewSessionSnapshotReconstructsIt() throws {
  var state = try reducer()
  let batch: RunEventBatch = try fixture("events-passed")
  _ = try apply([batch.events[0]], to: &state)
  state.interruptRunningAfterRestart()
  #expect(state.runs[runID]?.status == .interrupted)
  state.interruptRunningAfterRestart()
  #expect(state.runs[runID]?.sequence == 1)
  let newSession = UUID()
  var restored = RunReducer(sessionID: newSession, connectorID: connectorID)
  let snapshot = RunSnapshot(
    snapshotID: UUID(), projects: Array(state.projects.values), runs: [snapshotEntry()])
  _ = try restored.apply(snapshot, sessionID: newSession, connectorID: connectorID)
  #expect(restored.runs[runID]?.status == .running)
  #expect(restored.runs[runID]?.sessionID == newSession)
}

@Test func malformedEventTypesStatusesAndUUIDsFailDecoding() throws {
  let batch: RunEventBatch = try fixture("events-passed")
  let source = String(decoding: try JSONEncoder().encode(batch), as: UTF8.self)
  for (old, new) in [
    ("run.started", "run.changed"), ("passed\"", "other\""),
    (batch.events[0].runID.uuidString, "not-a-uuid"),
  ] {
    let invalid = Data(source.replacingOccurrences(of: old, with: new).utf8)
    #expect(throws: (any Error).self) {
      _ = try JSONDecoder().decode(RunEventBatch.self, from: invalid)
    }
  }
}

@Test func invalidDisplayNamesTimestampsAndRunnerAreRejected() throws {
  let batch: RunEventBatch = try fixture("events-passed")
  for data in [
    RunStartedData(displayName: "", startedAt: timestamp),
    RunStartedData(displayName: "line\nbreak", startedAt: timestamp),
    RunStartedData(displayName: String(repeating: "a", count: 121), startedAt: timestamp),
    RunStartedData(displayName: "Tests", runner: "gradle", startedAt: timestamp),
    RunStartedData(displayName: "Tests", startedAt: "2026-10-18T12:10:00+09:00"),
  ] {
    var state = try reducer()
    var event = batch.events[0]
    event.data = .started(data)
    expectError(.validationFailed, index: 0) { _ = try apply([event], to: &state) }
  }
  var state = try reducer()
  var event = batch.events[0]
  event.occurredAt = "not-a-time"
  expectError(.validationFailed, index: 0) { _ = try apply([event], to: &state) }
}

@Test func batchLimitIsEnforcedBeforeAnyMutation() throws {
  var state = try reducer()
  let batch: RunEventBatch = try fixture("events-passed")
  expectError(.validationFailed) {
    _ = try apply(Array(repeating: batch.events[0], count: 51), to: &state)
  }
  #expect(state.runs.isEmpty)
}

@Test func higherSequenceSnapshotCannotRestoreTerminalRunToRunning() throws {
  var state = try reducer()
  let batch: RunEventBatch = try fixture("events-passed")
  _ = try apply(batch.events, to: &state)
  let snapshot = RunSnapshot(
    snapshotID: UUID(), projects: Array(state.projects.values),
    runs: [snapshotEntry(sequence: 3)])
  expectError(.resyncRequired) {
    _ = try state.apply(snapshot, sessionID: sessionID, connectorID: connectorID)
  }
  #expect(state.runs[runID]?.status == .passed)
}

@Test func snapshotAdvancesSequenceAndEventAfterBoundaryIsPreserved() throws {
  var state = try reducer()
  let snapshot = RunSnapshot(
    snapshotID: UUID(), projects: Array(state.projects.values), runs: [snapshotEntry()])
  _ = try state.apply(snapshot, sessionID: sessionID, connectorID: connectorID)
  let batch: RunEventBatch = try fixture("events-passed")
  _ = try apply([batch.events[1]], to: &state)
  #expect(
    try state.apply(snapshot, sessionID: sessionID, connectorID: connectorID).acceptedRunIDs == [
      runID
    ])
  #expect(state.runs[runID]?.status == .passed)
  let later = RunSnapshot(
    snapshotID: UUID(), projects: Array(state.projects.values),
    runs: [snapshotEntry(status: .failed, sequence: 3)])
  #expect(
    try state.apply(later, sessionID: sessionID, connectorID: connectorID).acceptedRunIDs == [runID]
  )
  #expect(state.runs[runID]?.status == .failed)
}

@Test func nullableFinishFieldsRemainPresentOnTheWire() throws {
  let batch: RunEventBatch = try fixture("events-cancelled")
  let encoded = try JSONEncoder().encode(batch)
  let object = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
  let events = try #require(object["events"] as? [[String: Any]])
  let data = try #require(events[1]["data"] as? [String: Any])
  #expect(data["counts"] is NSNull)
  let passed: RunEventBatch = try fixture("events-passed")
  let passedObject = try #require(
    JSONSerialization.jsonObject(with: JSONEncoder().encode(passed)) as? [String: Any])
  let passedEvents = try #require(passedObject["events"] as? [[String: Any]])
  let passedData = try #require(passedEvents[1]["data"] as? [String: Any])
  #expect(passedData["reason"] is NSNull)
}

@Test func missingRequiredNullableFinishFieldsAreRejected() throws {
  let source = #"{"status":"cancelled","finished_at":"2026-10-18T03:10:00Z"}"#
  #expect(throws: (any Error).self) {
    _ = try JSONDecoder().decode(RunFinishedData.self, from: Data(source.utf8))
  }
}

@Test func displayNameLimitCountsUnicodeScalarsLikeJSONSchema() throws {
  var state = try reducer()
  var batch: RunEventBatch = try fixture("events-passed")
  batch.events[0].data = .started(
    RunStartedData(
      displayName: String(repeating: "e\u{0301}", count: 61), startedAt: timestamp))
  expectError(.validationFailed, index: 0) { _ = try apply([batch.events[0]], to: &state) }
}

@Test func impossibleCalendarDatesCannotBeNormalizedIntoValidEvents() throws {
  var state = try reducer()
  var batch: RunEventBatch = try fixture("events-passed")
  batch.events[0].occurredAt = "2026-02-30T03:10:00Z"
  expectError(.validationFailed, index: 0) { _ = try apply([batch.events[0]], to: &state) }
}

@Test(arguments: [1, 120])
func canonicallyEquivalentEventNameChangesConflict(_ count: Int) throws {
  var state = try reducer()
  let batch: RunEventBatch = try fixture("events-passed")
  var original = batch.events[0]
  original.data = .started(
    RunStartedData(displayName: String(repeating: "\u{00E9}", count: count), startedAt: timestamp))
  _ = try apply([original], to: &state)
  var changed = original
  changed.data = .started(
    RunStartedData(displayName: String(repeating: "e\u{0301}", count: count), startedAt: timestamp))
  expectError(.eventIDConflict, index: 0) { _ = try apply([changed], to: &state) }
  #expect(state.runs[runID]?.displayName.unicodeScalars.count == count)
  #expect(try apply([original], to: &state).duplicateEventIDs == [original.eventID])
}

@Test(arguments: [1, 120], [true, false])
func canonicallyEquivalentSnapshotNameChangesConflict(_ count: Int, _ projectName: Bool) throws {
  var state = try reducer()
  let originalName = String(repeating: "\u{00E9}", count: count)
  let changedName = String(repeating: "e\u{0301}", count: count)
  var original = RunSnapshot(
    snapshotID: UUID(), projects: [RunProject(projectID: projectID, displayName: "Project")],
    runs: [snapshotEntry()])
  if projectName {
    original.projects[0].displayName = originalName
  } else {
    original.runs[0].displayName = originalName
  }
  let first = try state.apply(original, sessionID: sessionID, connectorID: connectorID)
  var changed = original
  if projectName {
    changed.projects[0].displayName = changedName
  } else {
    changed.runs[0].displayName = changedName
  }
  expectError(.snapshotIDConflict) {
    _ = try state.apply(changed, sessionID: sessionID, connectorID: connectorID)
  }
  let storedName =
    projectName ? state.projects[projectID]?.displayName : state.runs[runID]?.displayName
  #expect(storedName?.unicodeScalars.count == count)
  #expect(try state.apply(original, sessionID: sessionID, connectorID: connectorID) == first)
}

@Test(arguments: ["occurred_at", "started_at", "finished_at"])
func nonASCIIFractionDigitsAreRejectedInEvents(_ field: String) throws {
  var state = try reducer()
  var batch: RunEventBatch = try fixture("events-passed")
  let invalidTime = "2026-10-18T03:10:00.\u{0661}Z"
  var failingIndex = 0
  switch field {
  case "occurred_at": batch.events[0].occurredAt = invalidTime
  case "started_at":
    batch.events[0].data = .started(RunStartedData(displayName: "Tests", startedAt: invalidTime))
  default:
    failingIndex = 1
    batch.events[1].data = .finished(
      RunFinishedData(status: .cancelled, finishedAt: invalidTime, counts: nil, reason: .userCancel)
    )
  }
  expectError(.validationFailed, index: failingIndex) { _ = try apply(batch.events, to: &state) }
  #expect(state.runs.isEmpty)
}

@Test(arguments: [true, false])
func nonASCIIFractionDigitsAreRejectedInSnapshots(_ startedAt: Bool) throws {
  var state = try reducer()
  var entry = snapshotEntry(status: .passed, sequence: 2)
  let invalidTime = "2026-10-18T03:10:00.\u{0661}Z"
  if startedAt { entry.startedAt = invalidTime } else { entry.finishedAt = invalidTime }
  let snapshot = RunSnapshot(
    snapshotID: UUID(), projects: Array(state.projects.values), runs: [entry])
  expectError(.validationFailed) {
    _ = try state.apply(snapshot, sessionID: sessionID, connectorID: connectorID)
  }
  #expect(state.runs.isEmpty)
}

private let gregorianTimestamps = [
  "0001-01-01T00:00:00Z", "9999-12-31T23:59:59Z", "1582-10-04T00:00:00Z",
  "1582-10-10T12:34:56Z", "1582-10-15T00:00:00Z", "1500-02-28T00:00:00Z",
  "1600-02-29T00:00:00Z", "1900-02-28T00:00:00Z", "2000-02-29T00:00:00Z",
  "2024-02-29T00:00:00Z", "2026-10-18T03:10:00.0Z",
  "1582-10-10T12:34:56.123456789Z",
  "9999-12-31T23:59:59." + String(repeating: "0123456789", count: 30) + "Z",
]

private let invalidGregorianTimestamps = [
  "0000-01-01T00:00:00Z", "10000-01-01T00:00:00Z", "001-01-01T00:00:00Z",
  "1500-02-29T00:00:00Z", "1900-02-29T00:00:00Z", "2026-02-29T00:00:00Z",
  "2026-04-31T00:00:00Z", "2026-00-01T00:00:00Z", "2026-13-01T00:00:00Z",
  "2026-01-00T00:00:00Z", "2026-01-32T00:00:00Z", "2026-01-01T24:00:00Z",
  "2026-01-01T00:60:00Z", "2026-01-01T00:00:60Z", "2026-01-01T00:00:00.Z",
  "2026-01-01T00:00:00.1.2Z", "2026-01-01T00:00:00.\u{0661}Z",
  "\u{0662}026-01-01T00:00:00Z", "2026-01-01T00:00:00Z\n",
  "2026-01-01T00:00:00Z\r\n", "\n2026-01-01T00:00:00Z",
  "2026-01-01T00:00:00.123Z\n", "2026-01-01T00:00:00+00:00",
  "2026-01-01T00:00:00z", "2026-01-01t00:00:00Z", "2026-1-01T00:00:00Z",
]

@Test(arguments: gregorianTimestamps)
func prolepticGregorianEventTimestampsAreAcceptedAndPreserved(_ value: String) throws {
  var state = try reducer()
  var batch: RunEventBatch = try fixture("events-cancelled")
  batch.events[0].occurredAt = value
  batch.events[0].data = .started(RunStartedData(displayName: "Tests", startedAt: value))
  batch.events[1].occurredAt = value
  batch.events[1].data = .finished(
    RunFinishedData(status: .cancelled, finishedAt: value, counts: nil, reason: .userCancel))
  #expect(try apply(batch.events, to: &state).acceptedEventIDs == batch.events.map(\.eventID))
  #expect(state.runs[runID]?.startedAt == value)
  #expect(state.runs[runID]?.finishedAt == value)
  #expect(try apply(batch.events, to: &state).duplicateEventIDs == batch.events.map(\.eventID))
}

@Test(arguments: gregorianTimestamps)
func prolepticGregorianSnapshotTimestampsAreAcceptedAndPreserved(_ value: String) throws {
  var state = try reducer()
  var entry = snapshotEntry(status: .cancelled, sequence: 2)
  entry.startedAt = value
  entry.finishedAt = value
  let snapshot = RunSnapshot(
    snapshotID: UUID(), projects: Array(state.projects.values), runs: [entry])
  #expect(
    try state.apply(snapshot, sessionID: sessionID, connectorID: connectorID).acceptedRunIDs == [
      runID
    ])
  #expect(state.runs[runID]?.startedAt == value)
  #expect(state.runs[runID]?.finishedAt == value)
}

@Test(arguments: invalidGregorianTimestamps)
func invalidGregorianEventTimestampsAreRejectedAtomically(_ value: String) throws {
  for field in ["occurred_at", "started_at", "finished_at"] {
    var state = try reducer()
    var batch: RunEventBatch = try fixture("events-cancelled")
    var index = 0
    switch field {
    case "occurred_at": batch.events[0].occurredAt = value
    case "started_at":
      batch.events[0].data = .started(RunStartedData(displayName: "Tests", startedAt: value))
    default:
      index = 1
      batch.events[1].data = .finished(
        RunFinishedData(status: .cancelled, finishedAt: value, counts: nil, reason: .userCancel))
    }
    expectError(.validationFailed, index: index) { _ = try apply(batch.events, to: &state) }
    #expect(state.runs.isEmpty)
  }
}

@Test(arguments: invalidGregorianTimestamps)
func invalidGregorianSnapshotTimestampsAreRejectedAtomically(_ value: String) throws {
  for startedAt in [true, false] {
    var state = try reducer()
    var entry = snapshotEntry(status: .cancelled, sequence: 2)
    if startedAt { entry.startedAt = value } else { entry.finishedAt = value }
    let snapshot = RunSnapshot(
      snapshotID: UUID(), projects: Array(state.projects.values), runs: [entry])
    expectError(.validationFailed) {
      _ = try state.apply(snapshot, sessionID: sessionID, connectorID: connectorID)
    }
    #expect(state.runs.isEmpty)
  }
}

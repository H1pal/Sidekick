import Foundation
import SidekickBridge
import SidekickCore

public enum ProjectConnection: String, Sendable { case connected, stale, offline }

public struct CompanionProject: Identifiable, Equatable, Sendable {
  public let id: UUID
  public let name: String
  public let connection: ProjectConnection
  public let runningCount: Int
  public let failedRunIDs: [UUID]
  public let status: RunStatus?
  public let reason: RunReason?
  public let successBadge: Bool
  public let runs: [RunRecord]

  public var statusText: String {
    let result: String
    if runningCount > 0 {
      result = "실행 중 \(runningCount)개"
    } else {
      switch status {
      case .running: result = "실행 결과 미확인"
      case .passed: result = "통과"
      case .failed: result = reason == .processError ? "실행 오류" : "테스트 실패"
      case .cancelled: result = "사용자 취소"
      case .unknown: result = reason == .noTests ? "실행된 테스트 없음" : "결과 미확정"
      case .interrupted: result = "실행 중단 · 결과 미확인"
      case nil: result = "대기"
      }
    }
    switch connection {
    case .connected: return result
    case .stale: return "연결 응답 지연 · 마지막 상태: \(result)"
    case .offline: return "연결 끊김 · 마지막 상태: \(result)"
    }
  }
}

/// Uses server receive cursors, never the client's wall clock, to choose a finish.
struct CompanionProjection {
  private var serverID: UUID?
  private var cursors: [UUID: UUID] = [:]
  private var successUntil: [UUID: TimeInterval] = [:]
  private var acknowledgedFailures: Set<UUID> = []

  mutating func acknowledge(_ runID: UUID) { acknowledgedFailures.insert(runID) }

  mutating func projects(from state: BridgeState, now: TimeInterval) -> [CompanionProject] {
    let newServer = serverID != state.serverInstanceID
    if newServer {
      serverID = state.serverInstanceID
      cursors = state.latestAcceptedFinishByProject.mapValues(\.eventID)
      successUntil.removeAll()
    }
    var projects: [UUID: RunProject] = [:]
    var connections: [UUID: ProjectConnection] = [:]
    var records: [UUID: RunRecord] = [:]
    // Project availability prefers the active session. Run records use only the
    // store's authoritative owner, including when multiple predecessors expired.
    let ordered = state.sessions.sorted {
      if $0.expired != $1.expired { return !$0.expired }
      return $0.sessionID.uuidString < $1.sessionID.uuidString
    }
    for session in ordered {
      for (id, project) in session.projects where projects[id] == nil {
        projects[id] = project
        connections[id] =
          state.stopped || session.expired || session.offlineProjectIDs.contains(id)
          ? .offline : session.stale ? .stale : .connected
      }
      for (id, record) in session.runs where state.runOwnerSessionIDs[id] == session.sessionID {
        records[id] = record
      }
    }
    for (projectID, finish) in state.latestAcceptedFinishByProject {
      if !newServer, cursors[projectID] != finish.eventID {
        cursors[projectID] = finish.eventID
        if records[finish.runID]?.status == .passed {
          successUntil[projectID] = now + 10
        } else {
          successUntil.removeValue(forKey: projectID)
        }
      }
    }
    return projects.values.map { project in
      let connection = connections[project.projectID] ?? .offline
      let runs = records.values.filter { $0.projectID == project.projectID }
      let activeRuns = runs.filter { run in
        run.status == .running
          && ordered.contains {
            $0.sessionID == state.runOwnerSessionIDs[run.runID]
              && !$0.expired && !$0.stale && !state.stopped
              && !$0.offlineProjectIDs.contains(project.projectID)
          }
      }.count
      let failures = runs.filter {
        $0.status == .failed && !acknowledgedFailures.contains($0.runID)
      }
      .map(\.runID).sorted { $0.uuidString < $1.uuidString }
      let latest = state.latestAcceptedFinishByProject[project.projectID].flatMap {
        records[$0.runID]
      }
      // A restored snapshot has no receive cursor. A single result can be shown, without celebration.
      let representative = latest ?? (runs.count == 1 ? runs.first : nil)
      return CompanionProject(
        id: project.projectID, name: project.displayName, connection: connection,
        runningCount: activeRuns, failedRunIDs: failures,
        status: activeRuns > 0
          ? .running : representative?.status ?? (runs.isEmpty ? nil : .unknown),
        reason: representative?.reason,
        successBadge: connection == .connected && (successUntil[project.projectID] ?? 0) > now,
        runs: runs.sorted { $0.runID.uuidString < $1.runID.uuidString })
    }.sorted {
      if $0.name != $1.name { return $0.name < $1.name }
      return $0.id.uuidString < $1.id.uuidString
    }
  }
}

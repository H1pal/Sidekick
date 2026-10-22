package dev.sidekick.contract

import java.util.UUID

enum class WireRunStatus(val value: String) {
    RUNNING("running"), PASSED("passed"), FAILED("failed"), CANCELLED("cancelled"), UNKNOWN("unknown")
}

enum class WireRunReason(val value: String) {
    TEST_FAILURE("test_failure"), PROCESS_ERROR("process_error"), USER_CANCEL("user_cancel"),
    NO_TESTS("no_tests"), INCOMPLETE_RESULTS("incomplete_results")
}

data class WireCounts(val passed: Long, val failed: Long, val skipped: Long, val total: Long)
data class WireProject(val projectId: UUID, val displayName: String)

sealed interface WireRunData
data class WireStartedData(val displayName: String, val runner: String, val startedAt: String) : WireRunData
data class WireFinishedData(
    val status: WireRunStatus, val finishedAt: String, val counts: WireCounts?, val reason: WireRunReason?
) : WireRunData

data class WireRunEvent(
    val eventId: UUID, val runId: UUID, val projectId: UUID, val sequence: Long,
    val occurredAt: String, val data: WireRunData
)
data class WireEventBatch(val events: List<WireRunEvent>)
data class WireSnapshotEntry(
    val runId: UUID, val projectId: UUID, val displayName: String, val sequence: Long,
    val status: WireRunStatus, val startedAt: String, val finishedAt: String? = null, val counts: WireCounts? = null
)
data class WireSnapshot(val snapshotId: UUID, val projects: List<WireProject>, val runs: List<WireSnapshotEntry>)
data class WireEventReceipt(
    val acceptedEventIds: List<UUID>, val duplicateEventIds: List<UUID>, val ignoredEventIds: List<UUID>
)
data class WireSnapshotReceipt(val acceptedRunIds: List<UUID>, val ignoredRunIds: List<UUID>)

class WireContractException(val kind: Kind) : IllegalArgumentException(kind.name) {
    enum class Kind { INVALID_JSON, SCHEMA_VIOLATION }
}

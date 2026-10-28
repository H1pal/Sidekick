package dev.sidekick.connection

import dev.sidekick.core.*
import dev.sidekick.contract.*
import java.util.UUID

/** Immutable metadata only. RunKey.sessionId remains the IDE result target identity. */
data class RunObservation(val key: RunKey, val displayName: String, val startedAt: String,
    val finishedAt: String?, val state: RunState, val summary: TestSummary?, val reason: RunReason?)

internal object RunWireMapper {
    fun snapshot(run: RunObservation): WireSnapshotEntry {
        val (status, counts, _) = finish(run)
        return WireSnapshotEntry(run.key.runId, run.key.projectId, name(run.displayName),
            if (run.state == RunState.RUNNING) 1 else 2, status, run.startedAt,
            if (run.state == RunState.RUNNING) null else requireNotNull(run.finishedAt), counts)
    }
    fun event(run: RunObservation, eventId: UUID): WireRunEvent {
        val data = if (run.state == RunState.RUNNING) WireStartedData(name(run.displayName), "idea_junit", run.startedAt)
        else {
            val (status, counts, reason) = finish(run)
            WireFinishedData(status, requireNotNull(run.finishedAt), counts, reason)
        }
        return WireRunEvent(eventId, run.key.runId, run.key.projectId, if (run.state == RunState.RUNNING) 1 else 2,
            if (run.state == RunState.RUNNING) run.startedAt else requireNotNull(run.finishedAt), data)
    }
    private fun finish(run: RunObservation): Triple<WireRunStatus, WireCounts?, WireRunReason?> {
        val c = run.summary
        val counts = c?.takeIf { it.complete && it.started >= 0 && it.passed >= 0 && it.failed >= 0 && it.ignored >= 0 &&
            it.started.toLong() == it.passed.toLong() + it.failed.toLong() + it.ignored.toLong() }
            ?.let { WireCounts(it.passed.toLong(), it.failed.toLong(), it.ignored.toLong(), it.started.toLong()) }
        return when (run.state) {
            RunState.RUNNING -> Triple(WireRunStatus.RUNNING, null, null)
            RunState.PASSED -> if (counts != null && counts.passed > 0 && counts.failed == 0L)
                Triple(WireRunStatus.PASSED, counts, null)
                else Triple(WireRunStatus.UNKNOWN, counts, WireRunReason.INCOMPLETE_RESULTS)
            RunState.FAILED -> Triple(WireRunStatus.FAILED, counts,
                if (run.reason == RunReason.TEST_FAILURE) WireRunReason.TEST_FAILURE else WireRunReason.PROCESS_ERROR)
            RunState.CANCELLED -> Triple(WireRunStatus.CANCELLED, counts, WireRunReason.USER_CANCEL)
            RunState.NO_TESTS -> Triple(WireRunStatus.UNKNOWN, counts, WireRunReason.NO_TESTS)
            RunState.UNKNOWN -> Triple(WireRunStatus.UNKNOWN, counts, WireRunReason.INCOMPLETE_RESULTS)
        }
    }
    fun name(value: String): String {
        val result = StringBuilder()
        var index = 0
        var count = 0
        while (index < value.length && count < 120) {
            val c = value[index++]
            if (c.code < 32 || c.code in 127..159 || c.isLowSurrogate()) continue
            if (c.isHighSurrogate()) {
                if (index >= value.length || !value[index].isLowSurrogate()) continue
                result.append(c).append(value[index++])
            } else result.append(c)
            count++
        }
        return result.toString().ifEmpty { "JUnit" }
    }
}

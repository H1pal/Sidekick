package dev.sidekick.core

import java.util.UUID

enum class RunReason { TEST_FAILURE, PROCESS_ERROR, USER_CANCEL, NO_TESTS, INCOMPLETE_RESULTS }

enum class RunState { RUNNING, PASSED, FAILED, CANCELLED, NO_TESTS, UNKNOWN }
data class TestSummary(val started: Int, val passed: Int, val failed: Int, val ignored: Int, val complete: Boolean)
data class RunEvidence(val exitCode: Int? = null, val stopRequested: Boolean = false, val summary: TestSummary? = null) {
    fun reason(): RunReason? = when (state()) {
        RunState.FAILED -> if ((summary?.failed ?: 0) > 0) RunReason.TEST_FAILURE else RunReason.PROCESS_ERROR
        RunState.CANCELLED -> RunReason.USER_CANCEL
        RunState.NO_TESTS -> RunReason.NO_TESTS
        RunState.UNKNOWN -> RunReason.INCOMPLETE_RESULTS
        else -> null
    }
    fun state(): RunState {
        if (exitCode == null) return RunState.RUNNING
        if (stopRequested) return RunState.CANCELLED
        if ((summary?.failed ?: 0) > 0 || exitCode != 0) return RunState.FAILED
        val result = summary ?: return RunState.UNKNOWN
        if (!result.complete || result.started != result.passed + result.failed + result.ignored) return RunState.UNKNOWN
        if (result.passed == 0) return RunState.NO_TESTS
        return RunState.PASSED
    }
}
data class RunKey(val projectId: UUID, val sessionId: UUID, val runId: UUID)
class RunRegistry<T>(val projectId: UUID, val sessionId: UUID = UUID.randomUUID(), private val capacity: Int = 50) {
    init { require(capacity > 0) }
    private val active = LinkedHashMap<RunKey, T>()
    private val completed = LinkedHashMap<RunKey, T>()
    @Synchronized fun register(target: T): RunKey {
        val key = RunKey(projectId, sessionId, UUID.randomUUID())
        active[key] = target
        return key
    }
    @Synchronized fun complete(key: RunKey) {
        val target = active.remove(key) ?: return
        completed[key] = target
        while (completed.size > capacity) completed.remove(completed.keys.first())
    }
    @Synchronized fun resolve(key: RunKey): T? = active[key] ?: completed[key]
    @Synchronized fun clear() { active.clear(); completed.clear() }
}

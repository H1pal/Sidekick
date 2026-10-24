package dev.sidekick.connection

import dev.sidekick.core.*
import dev.sidekick.contract.*
import org.junit.Assert.*
import org.junit.Test
import java.util.UUID

class RunWireMapperTest {
    private val key = RunKey(UUID.randomUUID(), UUID.randomUUID(), UUID.randomUUID())
    private val start = "2026-10-24T01:02:03Z"
    private val finish = "2026-10-24T01:02:04.123456789Z"
    private fun observation(state: RunState, counts: TestSummary? = null, reason: RunReason? = null) =
        RunObservation(key, "JUnit sample", start, if (state == RunState.RUNNING) null else finish, state, counts, reason)

    @Test fun `passed needs complete positive consistent counts`() {
        val passed = RunWireMapper.snapshot(observation(RunState.PASSED, TestSummary(3, 2, 0, 1, true)))
        assertEquals(WireRunStatus.PASSED, passed.status)
        assertEquals(WireCounts(2, 0, 1, 3), passed.counts)
        for (counts in listOf(null, TestSummary(0,0,0,0,true), TestSummary(2,1,0,0,true),
            TestSummary(1,1,0,0,false), TestSummary(1,-1,0,2,true))) {
            val data = RunWireMapper.event(observation(RunState.PASSED, counts), UUID.randomUUID()).data as WireFinishedData
            assertEquals(WireRunStatus.UNKNOWN, data.status)
            assertEquals(WireRunReason.INCOMPLETE_RESULTS, data.reason)
        }
    }
    @Test fun `no tests failure cancellation and incomplete results retain honest meaning`() {
        val noTests = RunWireMapper.event(observation(RunState.NO_TESTS, TestSummary(0,0,0,0,true), RunReason.NO_TESTS), UUID.randomUUID()).data as WireFinishedData
        assertEquals(WireRunStatus.UNKNOWN, noTests.status); assertEquals(WireRunReason.NO_TESTS, noTests.reason)
        assertEquals(WireRunStatus.CANCELLED, RunWireMapper.snapshot(observation(RunState.CANCELLED)).status)
        val failed = RunWireMapper.event(observation(RunState.FAILED, TestSummary(2,0,1,0,false), RunReason.TEST_FAILURE), UUID.randomUUID()).data as WireFinishedData
        assertEquals(WireRunStatus.FAILED, failed.status); assertNull(failed.counts)
        assertEquals(WireRunReason.TEST_FAILURE, failed.reason)
    }
    @Test fun `wire preserves run project timestamps and never substitutes IDE session as server session`() {
        val id = UUID.randomUUID()
        val event = RunWireMapper.event(observation(RunState.RUNNING), id)
        assertEquals(id, event.eventId); assertEquals(key.runId, event.runId); assertEquals(key.projectId, event.projectId)
        assertEquals(1L, event.sequence); assertEquals(start, event.occurredAt)
        assertEquals(WireStartedData("JUnit sample", "idea_junit", start), event.data)
        assertEquals(2L, RunWireMapper.snapshot(observation(RunState.FAILED)).sequence)
        RunWireCodec.encode(WireEventBatch(listOf(event)))
    }
    @Test fun `display names are scalar bounded and exclude controls or malformed surrogate text`() {
        assertEquals("JUnit", RunWireMapper.name("\u0000\u009f"))
        assertEquals("🐾".repeat(120), RunWireMapper.name("🐾".repeat(121)))
        assertEquals("ab", RunWireMapper.name("a\n\uD800b"))
    }
}

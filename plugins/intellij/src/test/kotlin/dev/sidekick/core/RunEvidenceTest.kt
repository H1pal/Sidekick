package dev.sidekick.core

import org.junit.Assert.*
import org.junit.Test
import java.util.UUID

class RunEvidenceTest {
    private val passed = TestSummary(2, 2, 0, 0, true)
    @Test fun `process error reason distinguishes a test failure`() { assertEquals(RunReason.PROCESS_ERROR, RunEvidence(1).reason()) }
    @Test fun `test failure reason distinguishes a process error`() { assertEquals(RunReason.TEST_FAILURE, RunEvidence(1, summary = TestSummary(1, 0, 1, 0, true)).reason()) }
    @Test fun `missing result reason is explicit`() { assertEquals(RunReason.INCOMPLETE_RESULTS, RunEvidence(0).reason()) }
    @Test fun `process starting is running`() { assertEquals(RunState.RUNNING, RunEvidence().state()) }
    @Test fun `only completed tests and clean exit pass`() { assertEquals(RunState.PASSED, RunEvidence(0, summary = passed).state()) }
    @Test fun `reported failure is failure`() { assertEquals(RunState.FAILED, RunEvidence(1, summary = TestSummary(2, 1, 1, 0, true)).state()) }
    @Test fun `explicit user stop wins over partial pass`() { assertEquals(RunState.CANCELLED, RunEvidence(137, true, passed).state()) }
    @Test fun `completed empty suite is no tests`() { assertEquals(RunState.NO_TESTS, RunEvidence(0, summary = TestSummary(0, 0, 0, 0, true)).state()) }
    @Test fun `clean exit without test result is unknown`() { assertEquals(RunState.UNKNOWN, RunEvidence(0).state()) }
    @Test fun `interrupted result cannot pass`() { assertEquals(RunState.UNKNOWN, RunEvidence(0, summary = passed.copy(complete = false)).state()) }
    @Test fun `all ignored is not pass`() { assertEquals(RunState.NO_TESTS, RunEvidence(0, summary = TestSummary(2, 0, 0, 2, true)).state()) }
    @Test fun `nonzero process exit is failed even with passed tests`() { assertEquals(RunState.FAILED, RunEvidence(1, summary = passed).state()) }
    @Test fun `nonzero process exit without results is failed`() { assertEquals(RunState.FAILED, RunEvidence(1).state()) }
    @Test fun `observed failed test survives incomplete tree`() { assertEquals(RunState.FAILED, RunEvidence(0, summary = TestSummary(2, 0, 1, 0, false)).state()) }
    @Test fun `test finish before process exit waits`() { assertEquals(RunState.RUNNING, RunEvidence(summary = passed).state()) }
    @Test fun `counts that omit a started test are unknown`() { assertEquals(RunState.UNKNOWN, RunEvidence(0, summary = passed.copy(started = 3)).state()) }
    @Test fun `registry opens exact run with simultaneous runs`() {
        val registry = RunRegistry<Any>(UUID.randomUUID())
        val first = Any(); val second = Any()
        val a = registry.register(first); val b = registry.register(second)
        assertNotEquals(a.runId, b.runId)
        assertSame(first, registry.resolve(a)); assertSame(second, registry.resolve(b))
    }
    @Test fun `result history releases old descriptors`() {
        val registry = RunRegistry<Any>(UUID.randomUUID(), capacity = 2)
        val old = registry.register(Any()); registry.complete(old)
        val kept = registry.register(Any()); registry.complete(kept)
        val newest = registry.register(Any()); registry.complete(newest)
        assertNull(registry.resolve(old)); assertNotNull(registry.resolve(kept))
    }
    @Test fun `long running result survives fifty one other completed runs`() {
        val registry = RunRegistry<Any>(UUID.randomUUID())
        val target = Any()
        val running = registry.register(target)
        val completed = (1..51).map {
            registry.register(Any()).also { key -> registry.complete(key) }
        }
        assertSame(target, registry.resolve(running))
        assertNull(registry.resolve(completed.first()))
        assertNotNull(registry.resolve(completed.last()))
        registry.complete(running)
        assertSame(target, registry.resolve(running))
        assertNull(registry.resolve(completed[1]))
    }
    @Test fun `completion order determines retained results`() {
        val registry = RunRegistry<Any>(UUID.randomUUID(), capacity = 1)
        val longRun = registry.register(Any())
        val shortRun = registry.register(Any())
        registry.complete(shortRun)
        registry.complete(longRun)
        assertNotNull(registry.resolve(longRun))
        assertNull(registry.resolve(shortRun))
    }
    @Test fun `wrong project and old session cannot resolve`() {
        val registry = RunRegistry<Any>(UUID.randomUUID())
        val key = registry.register(Any())
        assertNull(registry.resolve(key.copy(projectId = UUID.randomUUID())))
        assertNull(registry.resolve(key.copy(sessionId = UUID.randomUUID())))
    }
    @Test fun `project disposal clears results`() {
        val registry = RunRegistry<Any>(UUID.randomUUID())
        val key = registry.register(Any()); registry.clear()
        assertNull(registry.resolve(key))
    }
}

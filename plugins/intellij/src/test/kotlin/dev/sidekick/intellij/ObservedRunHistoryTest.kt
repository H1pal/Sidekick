package dev.sidekick.intellij

import dev.sidekick.core.*
import org.junit.Assert.*
import org.junit.Test
import java.util.UUID

class ObservedRunHistoryTest {
    private fun key() = RunKey(UUID.randomUUID(), UUID.randomUUID(), UUID.randomUUID())

    @Test fun `chooser labels name and distinguish repeated runs`() {
        val first = ObservedRun(key(), RunState.PASSED, TestSummary(1, 1, 0, 0, true), displayName = "ExampleSuite")
        val second = first.copy(key = first.key.copy(runId = UUID.randomUUID()))

        assertEquals("passed · ExampleSuite · ${first.key.runId} · tests=1", first.toString())
        assertEquals("passed · ExampleSuite · ${second.key.runId} · tests=1", second.toString())
        assertEquals("running · JUnit · ${first.key.runId} · tests=?",
            ObservedRun(first.key, RunState.RUNNING, null).toString())
    }

    @Test fun `snapshot retains active run while fifty one others complete`() {
        val history = ObservedRunHistory()
        val active = ObservedRun(key(), RunState.RUNNING, null)
        history.publish(active)
        val completed = (1..51).map {
            ObservedRun(key(), RunState.PASSED, TestSummary(1, 1, 0, 0, true)).also { run ->
                history.publish(run.copy(state = RunState.RUNNING, summary = null))
                history.publish(run)
            }
        }
        assertEquals(51, history.snapshot().size)
        assertTrue(history.snapshot().contains(active))
        assertFalse(history.snapshot().contains(completed.first()))
        assertTrue(history.snapshot().contains(completed.last()))
        history.publish(active.copy(state = RunState.CANCELLED))
        assertEquals(50, history.snapshot().size)
        assertTrue(history.snapshot().any { it.key == active.key && it.state == RunState.CANCELLED })
        assertFalse(history.snapshot().contains(completed[1]))
    }

    @Test fun `disposal releases active and completed snapshots`() {
        val history = ObservedRunHistory()
        history.publish(ObservedRun(key(), RunState.RUNNING, null))
        history.publish(ObservedRun(key(), RunState.FAILED, null))
        history.clear()
        assertTrue(history.snapshot().isEmpty())
    }
}

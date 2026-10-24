package dev.sidekick.connection

import dev.sidekick.core.*
import dev.sidekick.intellij.*
import org.junit.Assert.*
import org.junit.Test
import java.util.UUID

class ObserverBoundaryTest {
    @Test fun `EDT publication metadata remains immutable across later completion`() {
        val key=RunKey(UUID.randomUUID(),UUID.randomUUID(),UUID.randomUUID())
        val start=ObservedRun(key,RunState.RUNNING,null,displayName="JUnit",startedAt="2026-10-25T01:02:03.123Z")
        val history=ObservedRunHistory();history.publish(start)
        val captured=history.snapshot().single().metadata()!!
        val finish=start.copy(state=RunState.UNKNOWN,reason=RunReason.INCOMPLETE_RESULTS,finishedAt="2026-10-25T01:02:04.456Z")
        history.publish(finish)
        assertEquals(RunState.RUNNING,captured.state);assertNull(captured.finishedAt)
        val completed=history.snapshot().single().metadata()!!
        assertEquals(captured.startedAt,completed.startedAt)
        assertEquals("2026-10-25T01:02:04.456Z",completed.finishedAt)
        assertEquals(key,completed.key);assertEquals(key.sessionId,completed.key.sessionId)
        assertEquals(key.runId,RunWireMapper.event(completed,UUID.randomUUID()).runId)
    }
    @Test fun `legacy diagnostic observations without capture time never fabricate network timestamps`() {
        val run=ObservedRun(RunKey(UUID.randomUUID(),UUID.randomUUID(),UUID.randomUUID()),RunState.RUNNING,null)
        assertNull(run.metadata())
    }
}

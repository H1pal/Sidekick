package dev.sidekick.contract

import com.google.gson.JsonParser
import org.junit.Assert.*
import org.junit.Test
import java.util.UUID

class RunWireCodecTest {
    @Test fun `the shared snapshot preserves distinct project IDs with identical display names`() {
        val snapshot = RunWireCodec.decodeSnapshot(fixture("snapshot-initial"))
        assertEquals(UUID.fromString("50000000-0000-4000-8000-000000000001"), snapshot.snapshotId)
        assertEquals(2, snapshot.projects.size)
        assertEquals("JUnit project", snapshot.projects[0].displayName)
        assertEquals(snapshot.projects[0].displayName, snapshot.projects[1].displayName)
        assertNotEquals(snapshot.projects[0].projectId, snapshot.projects[1].projectId)
        assertTrue(snapshot.runs.isEmpty())
        assertEquals(JsonParser.parseString(fixture("snapshot-initial")), JsonParser.parseString(RunWireCodec.encode(snapshot)))
    }

    @Test fun `all six shared event fixtures retain terminal status reason and exact fields`() {
        val cases = listOf(
            Triple("passed", WireRunStatus.PASSED, null),
            Triple("failed", WireRunStatus.FAILED, WireRunReason.TEST_FAILURE),
            Triple("process-error", WireRunStatus.FAILED, WireRunReason.PROCESS_ERROR),
            Triple("cancelled", WireRunStatus.CANCELLED, WireRunReason.USER_CANCEL),
            Triple("no-tests", WireRunStatus.UNKNOWN, WireRunReason.NO_TESTS),
            Triple("incomplete", WireRunStatus.UNKNOWN, WireRunReason.INCOMPLETE_RESULTS)
        )
        for ((name, expectedStatus, expectedReason) in cases) {
            val source = fixture("events-$name")
            val batch = RunWireCodec.decodeEventBatch(source)
            assertEquals(name, 2, batch.events.size)
            val start = batch.events[0]
            assertEquals(1L, start.sequence)
            assertEquals(UUID.fromString("30000000-0000-4000-8000-000000000001"), start.projectId)
            assertEquals(WireStartedData("ExampleTest", "idea_junit", "2026-10-18T03:10:00Z"), start.data)
            val finish = batch.events[1]
            assertEquals(2L, finish.sequence)
            assertEquals(start.runId, finish.runId)
            val data = finish.data as WireFinishedData
            assertEquals(name, expectedStatus, data.status)
            assertEquals(name, expectedReason, data.reason)
            assertEquals(JsonParser.parseString(source), JsonParser.parseString(RunWireCodec.encode(batch)))
        }
    }

    private fun fixture(name: String): String = requireNotNull(javaClass.getResourceAsStream("/$name.json")) {
        "Shared contract fixture missing"
    }.bufferedReader(Charsets.UTF_8).use { it.readText() }
}

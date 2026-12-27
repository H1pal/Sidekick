package dev.sidekick.contract

import com.google.gson.JsonArray
import com.google.gson.JsonNull
import com.google.gson.JsonObject
import com.google.gson.JsonParser
import com.google.gson.JsonPrimitive
import org.junit.Assert.*
import org.junit.Test
import java.math.BigDecimal
import java.util.UUID

class RunWireBoundaryTest {
    @Test fun `malformed and lenient JSON forms are rejected without reflecting input`() {
        for (source in listOf("", "{", "{'events':[]}", "{events:[]}", "{\"events\":[]} {}", "/* secret */{\"events\":[]}", "{\"events\":[],}")) {
            val error = assertThrows(WireContractException::class.java) { RunWireCodec.decodeEventBatch(source) }
            assertEquals(WireContractException.Kind.INVALID_JSON, error.kind)
            assertEquals("INVALID_JSON", error.message)
        }
    }

    @Test fun `required wire fields never coerce strings numbers booleans or null`() {
        val mutations: List<(JsonObject) -> Unit> = listOf(
            { it.remove("event_id") }, { it.add("event_id", JsonNull.INSTANCE) },
            { it.addProperty("event_id", "1-1-1-1-1") }, { it.addProperty("event_id", 17) },
            { it.addProperty("project_id", true) }, { it.addProperty("sequence", "1") },
            { it.addProperty("sequence", true) }, { it.addProperty("sequence", 1.5) },
            { it.add("sequence", JsonPrimitive(BigDecimal("9223372036854775808"))) },
            { it.addProperty("sequence", 0) }, { it.addProperty("occurred_at", 42) },
            { it.addProperty("type", "run.succeeded") }, { it.add("data", JsonArray()) },
            { it.getAsJsonObject("data").addProperty("display_name", 123) },
            { it.getAsJsonObject("data").addProperty("runner", "gradle") },
            { it.addProperty("sequence", 2) }
        )
        mutations.forEachIndexed { index, change -> assertSchema("event mutation $index", changeEvent(0, change)) }
        for (source in listOf("[]", "null", "{\"events\":null}", "{\"events\":{}}", "{}")) assertSchema(source, source)
    }

    @Test fun `integer valued JSON decimal and exponent notation preserve exact Long values`() {
        for (number in listOf("1.0", "1e0")) {
            val source = changeEvent(0) { it.add("sequence", JsonParser.parseString(number)) }
            assertEquals(1L, RunWireCodec.decodeEventBatch(source).events[0].sequence)
        }
        val source = changeEvent(1) {
            it.getAsJsonObject("data").add("counts", JsonParser.parseString("""{"passed":9007199254740993,"failed":0,"skipped":0,"total":9007199254740993}"""))
        }
        val counts = (RunWireCodec.decodeEventBatch(source).events[1].data as WireFinishedData).counts
        assertEquals(9007199254740993L, counts?.total)
    }

    @Test fun `UUID case compares by value while abbreviated UUIDs are rejected`() {
        val upper = "ABCDEF00-0000-4000-8000-000000000001"
        val first = RunWireCodec.decodeEventBatch(changeEvent(0) { it.addProperty("event_id", upper) }).events[0]
        val second = RunWireCodec.decodeEventBatch(changeEvent(0) { it.addProperty("event_id", upper.lowercase()) }).events[0]
        assertEquals(first.eventId, second.eventId)
        for (bad in listOf("1-1-1-1-1", " $upper", "$upper ", "{$upper}", upper.replace("-", ""))) {
            assertSchema(bad, changeEvent(0) { it.addProperty("event_id", bad) })
        }
    }

    @Test fun `timestamps use ASCII digits real calendar dates and preserved arbitrary fraction text`() {
        val fraction = "2024-02-29T23:59:59.123456789123456789Z"
        val valid = RunWireCodec.decodeEventBatch(changeEvent(0) {
            it.addProperty("occurred_at", fraction)
            it.getAsJsonObject("data").addProperty("started_at", fraction)
        })
        assertEquals(fraction, valid.events[0].occurredAt)
        assertEquals(fraction, (valid.events[0].data as WireStartedData).startedAt)
        for (bad in listOf("0000-01-01T00:00:00Z", "1500-02-29T00:00:00Z", "1900-02-29T00:00:00Z", "2026-02-30T03:10:00Z", "2026-13-01T03:10:00Z", "2026-10-18T24:00:00Z", "2026-10-18T03:10:60Z", "2026-10-18T03:10:00.١Z", "２０２６-10-18T03:10:00Z", "2026-10-18T03:10:00+00:00", "2026-10-18T03:10:00Z\n")) {
            assertSchema(bad, changeEvent(0) { it.addProperty("occurred_at", bad) })
            assertSchema(bad, changeEvent(0) { it.getAsJsonObject("data").addProperty("started_at", bad) })
            assertSchema(bad, changeEvent(1) { it.getAsJsonObject("data").addProperty("finished_at", bad) })
        }
    }

    @Test fun `timestamps use a proleptic Gregorian calendar independent of platform cutovers`() {
        for (stamp in listOf("0001-01-01T00:00:00Z", "1582-10-10T00:00:00Z", "1600-02-29T00:00:00Z", "9999-12-31T23:59:59Z")) {
            val decoded = RunWireCodec.decodeEventBatch(changeEvent(0) { it.addProperty("occurred_at", stamp) })
            assertEquals(stamp, decoded.events[0].occurredAt)
            assertEquals(decoded, RunWireCodec.decodeEventBatch(RunWireCodec.encode(decoded)))
        }
    }

    @Test fun `counts accept exact Long maximum and reject overflow in either sum step`() {
        val source = changeEvent(1) { it.getAsJsonObject("data").add("counts", JsonParser.parseString(
            """{"passed":9223372036854775807,"failed":0,"skipped":0,"total":9223372036854775807}""")) }
        val decoded = RunWireCodec.decodeEventBatch(source)
        assertEquals(Long.MAX_VALUE, (decoded.events[1].data as WireFinishedData).counts?.passed)
        assertEquals(decoded, RunWireCodec.decodeEventBatch(RunWireCodec.encode(decoded)))
        assertSchema("second sum overflow", changeEvent(1) { it.getAsJsonObject("data").add("counts", JsonParser.parseString(
            """{"passed":9223372036854775806,"failed":1,"skipped":1,"total":9223372036854775807}""")) })
        val sequenceOne = RunWireCodec.decodeEventBatch(changeEvent(1) { it.addProperty("sequence", 1) })
        assertEquals(1L, sequenceOne.events[1].sequence)
    }

    @Test fun `display names count Unicode scalars and reject controls or unpaired surrogates`() {
        for (name in listOf("가", "🐾".repeat(120), "é".repeat(120), "e\u0301".repeat(60))) {
            val batch = RunWireCodec.decodeEventBatch(changeEvent(0) { it.getAsJsonObject("data").addProperty("display_name", name) })
            assertEquals(name, (batch.events[0].data as WireStartedData).displayName)
            assertTrue(RunWireCodec.encode(batch).contains(name))
        }
        for (name in listOf("", "a".repeat(121), "e\u0301".repeat(120), "x\u0000", "x\u001f", "x\u007f", "x\u009f", String(charArrayOf('\uD800')))) {
            assertSchema("invalid scalar name", changeEvent(0) { it.getAsJsonObject("data").addProperty("display_name", name) })
        }
    }

    @Test fun `canonically equivalent names preserve distinct scalar contents`() {
        val first = RunWireCodec.decodeEventBatch(changeEvent(0) { it.getAsJsonObject("data").addProperty("display_name", "é") })
        val second = RunWireCodec.decodeEventBatch(changeEvent(0) { it.getAsJsonObject("data").addProperty("display_name", "e\u0301") })
        assertNotEquals(first, second)
        assertNotEquals(RunWireCodec.encode(first), RunWireCodec.encode(second))
    }

    @Test fun `finished events require explicit nullable counts and reason`() {
        val empty = RunWireCodec.decodeEventBatch(changeEvent(1) {
            it.getAsJsonObject("data").apply { addProperty("status", "unknown"); add("counts", JsonNull.INSTANCE); add("reason", JsonNull.INSTANCE) }
        })
        val encodedData = JsonParser.parseString(RunWireCodec.encode(empty)).asJsonObject.getAsJsonArray("events")[1].asJsonObject.getAsJsonObject("data")
        assertTrue(encodedData.has("counts")); assertTrue(encodedData["counts"].isJsonNull)
        assertTrue(encodedData.has("reason")); assertTrue(encodedData["reason"].isJsonNull)
        for (field in listOf("counts", "reason")) assertSchema(field, changeEvent(1) { it.getAsJsonObject("data").remove(field) })
        for (field in listOf("status", "reason")) {
            assertSchema(field, changeEvent(1) { it.getAsJsonObject("data").addProperty(field, "unexpected") })
            assertSchema(field, changeEvent(1) { it.getAsJsonObject("data").addProperty(field, 7) })
        }
        for (status in listOf("running", "interrupted")) assertSchema(status, changeEvent(1) { it.getAsJsonObject("data").addProperty("status", status) })
    }

    @Test fun `counts reject negative fractional coerced incomplete and overflowing sums`() {
        val invalid = listOf(
            """{"passed":-1,"failed":0,"skipped":0,"total":-1}""",
            """{"passed":1,"failed":0,"skipped":0,"total":2}""",
            """{"passed":1.5,"failed":0,"skipped":0,"total":1.5}""",
            """{"passed":"1","failed":0,"skipped":0,"total":1}""",
            """{"passed":true,"failed":0,"skipped":0,"total":1}""",
            """{"passed":1,"failed":0,"total":1}""",
            """{"passed":9223372036854775807,"failed":1,"skipped":0,"total":0}""",
            """{"passed":9223372036854775808,"failed":0,"skipped":0,"total":9223372036854775808}"""
        )
        for (counts in invalid) assertSchema("invalid counts", changeEvent(1) { it.getAsJsonObject("data").add("counts", JsonParser.parseString(counts)) })
    }

    @Test fun `passed requires at least one passed test and zero failures`() {
        for (counts in listOf("null", """{"passed":0,"failed":0,"skipped":1,"total":1}""", """{"passed":1,"failed":1,"skipped":0,"total":2}""")) {
            assertSchema("invalid success", changeEvent(1) { it.getAsJsonObject("data").add("counts", JsonParser.parseString(counts)) })
        }
        val source = changeEvent(1) { it.getAsJsonObject("data").addProperty("reason", "incomplete_results") }
        assertEquals(WireRunReason.INCOMPLETE_RESULTS, (RunWireCodec.decodeEventBatch(source).events[1].data as WireFinishedData).reason)
    }

    @Test fun `event batches accept fifty items and reject fifty one`() {
        val root = shared("events-passed")
        val event = root.getAsJsonArray("events")[0]
        for ((size, valid) in listOf(50 to true, 51 to false)) {
            val source = JsonObject().apply { add("events", JsonArray().apply { repeat(size) { add(event.deepCopy()) } }) }.toString()
            if (valid) assertEquals(50, RunWireCodec.decodeEventBatch(source).events.size) else assertSchema("large batch", source)
        }
        assertTrue(RunWireCodec.decodeEventBatch("{\"events\":[]}").events.isEmpty())
    }

    @Test fun `unknown optional fields are ignored throughout the payload`() {
        val source = shared("events-passed").apply {
            addProperty("future", "ignored")
            getAsJsonArray("events")[0].asJsonObject.apply {
                add("future", JsonArray()); getAsJsonObject("data").addProperty("future", true)
            }
            getAsJsonArray("events")[1].asJsonObject.getAsJsonObject("data").getAsJsonObject("counts").addProperty("future", 1)
        }
        assertEquals(RunWireCodec.decodeEventBatch(shared("events-passed").toString()), RunWireCodec.decodeEventBatch(source.toString()))
    }

    @Test fun `snapshot entries preserve running and terminal state with optional nulls`() {
        val running = snapshotWithRun()
        val decoded = RunWireCodec.decodeSnapshot(running.toString())
        assertEquals(WireRunStatus.RUNNING, decoded.runs.single().status)
        assertNull(decoded.runs.single().counts); assertNull(decoded.runs.single().finishedAt)
        val explicit = running.deepCopy().apply { getAsJsonArray("runs")[0].asJsonObject.apply {
            add("counts", JsonNull.INSTANCE); add("finished_at", JsonNull.INSTANCE)
        } }
        assertEquals(decoded, RunWireCodec.decodeSnapshot(explicit.toString()))
        val terminal = running.deepCopy().apply { getAsJsonArray("runs")[0].asJsonObject.apply {
            addProperty("status", "unknown"); addProperty("finished_at", "2026-10-18T03:10:01Z")
        } }
        val finalSnapshot = RunWireCodec.decodeSnapshot(terminal.toString())
        assertEquals(finalSnapshot, RunWireCodec.decodeSnapshot(RunWireCodec.encode(finalSnapshot)))
        for (mutation in listOf<(JsonObject) -> Unit>(
            { it.addProperty("finished_at", "2026-10-18T03:10:01Z") },
            { it.addProperty("status", "passed") }, { it.addProperty("status", "interrupted") },
            { it.addProperty("started_at", "2026-02-30T03:10:00Z") },
            { it.addProperty("project_id", "30000000-0000-4000-8000-000000000099") },
            { it.addProperty("sequence", 0) }, { it.addProperty("display_name", "") }
        )) {
            val invalid = running.deepCopy().apply { mutation(getAsJsonArray("runs")[0].asJsonObject) }
            assertSnapshotSchema(invalid.toString())
        }
        val missingFinish = terminal.deepCopy().apply { getAsJsonArray("runs")[0].asJsonObject.remove("finished_at") }
        assertSnapshotSchema(missingFinish.toString())
    }

    @Test fun `snapshot project and run names preserve canonically equivalent scalar spellings independently`() {
        val precomposed = "\u00e9".repeat(60)
        val decomposed = "e\u0301".repeat(60)
        val original = snapshotWithRun().apply {
            getAsJsonArray("projects")[0].asJsonObject.addProperty("display_name", precomposed)
            getAsJsonArray("runs")[0].asJsonObject.addProperty("display_name", precomposed)
        }
        val baseline = RunWireCodec.decodeSnapshot(original.toString())
        val baselineJson = RunWireCodec.encode(baseline)
        assertEquals(precomposed, baseline.projects.first().displayName)
        assertEquals(precomposed, baseline.runs.single().displayName)
        assertEquals(baseline, RunWireCodec.decodeSnapshot(baselineJson))

        val changedProject = baseline.projects.first().copy(displayName = decomposed)
        val changedRun = baseline.runs.single().copy(displayName = decomposed)
        val variants = listOf(
            "projects" to baseline.copy(projects = listOf(changedProject) + baseline.projects.drop(1)),
            "runs" to baseline.copy(runs = listOf(changedRun))
        )
        for ((field, expected) in variants) {
            val changed = original.deepCopy().apply {
                getAsJsonArray(field)[0].asJsonObject.addProperty("display_name", decomposed)
            }
            val decoded = RunWireCodec.decodeSnapshot(changed.toString())
            val encoded = RunWireCodec.encode(decoded)
            assertEquals(field, expected, decoded)
            assertNotEquals(field, baselineJson, encoded)
            assertEquals(field, expected, RunWireCodec.decodeSnapshot(encoded))
        }
    }

    @Test fun `snapshot limits and distinct identities are enforced`() {
        val root = snapshotWithRun()
        val duplicateProject = root.deepCopy().apply { getAsJsonArray("projects").add(getAsJsonArray("projects")[0].deepCopy()) }
        val duplicateRun = root.deepCopy().apply { getAsJsonArray("runs").add(getAsJsonArray("runs")[0].deepCopy()) }
        assertSnapshotSchema(duplicateProject.toString()); assertSnapshotSchema(duplicateRun.toString())
        for ((size, valid) in listOf(20 to true, 21 to false)) {
            val projects = JsonArray().apply { repeat(size) { index -> add(JsonObject().apply {
                addProperty("project_id", UUID(0, index.toLong()).toString()); addProperty("display_name", "Project")
            }) } }
            val source = shared("snapshot-initial").apply { add("projects", projects) }.toString()
            if (valid) assertEquals(20, RunWireCodec.decodeSnapshot(source).projects.size) else assertSnapshotSchema(source)
        }
        for ((size, valid) in listOf(200 to true, 201 to false)) {
            val runs = JsonArray().apply { repeat(size) { index -> add(root.getAsJsonArray("runs")[0].deepCopy().asJsonObject.apply {
                addProperty("run_id", UUID(0, index.toLong()).toString())
            }) } }
            val source = root.deepCopy().apply { add("runs", runs) }.toString()
            if (valid) assertEquals(200, RunWireCodec.decodeSnapshot(source).runs.size) else assertSnapshotSchema(source)
        }
    }

    @Test fun `encoding invalid constructed payloads cannot bypass wire validation`() {
        val batch = RunWireCodec.decodeEventBatch(shared("events-passed").toString())
        val badEvent = batch.events[0].copy(sequence = 0)
        assertThrows(WireContractException::class.java) { RunWireCodec.encode(WireEventBatch(listOf(badEvent))) }
        val snapshot = RunWireCodec.decodeSnapshot(snapshotWithRun().toString())
        assertThrows(WireContractException::class.java) { RunWireCodec.encode(snapshot.copy(runs = listOf(snapshot.runs[0].copy(status = WireRunStatus.PASSED)))) }
    }

    private fun changeEvent(index: Int, mutation: (JsonObject) -> Unit): String = shared("events-passed").apply {
        mutation(getAsJsonArray("events")[index].asJsonObject)
    }.toString()
    private fun shared(name: String): JsonObject = requireNotNull(javaClass.getResourceAsStream("/$name.json"))
        .bufferedReader(Charsets.UTF_8).use { JsonParser.parseReader(it).asJsonObject }
    private fun snapshotWithRun() = shared("snapshot-initial").apply { getAsJsonArray("runs").add(JsonParser.parseString("""{
        "run_id":"20000000-0000-4000-8000-000000000001","project_id":"30000000-0000-4000-8000-000000000001",
        "display_name":"ExampleTest","sequence":1,"status":"running","started_at":"2026-10-18T03:10:00Z"
    }""")) }
    private fun assertSchema(label: String, source: String) {
        val error = assertThrows(label, WireContractException::class.java) { RunWireCodec.decodeEventBatch(source) }
        assertEquals(WireContractException.Kind.SCHEMA_VIOLATION, error.kind)
    }
    private fun assertSnapshotSchema(source: String) {
        val error = assertThrows(WireContractException::class.java) { RunWireCodec.decodeSnapshot(source) }
        assertEquals(WireContractException.Kind.SCHEMA_VIOLATION, error.kind)
    }
}

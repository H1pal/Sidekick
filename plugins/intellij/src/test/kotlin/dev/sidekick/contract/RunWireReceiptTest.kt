package dev.sidekick.contract

import org.junit.Assert.*
import org.junit.Test
import java.util.UUID

class RunWireReceiptTest {
    private val first = UUID.fromString("abcdef00-0000-4000-8000-000000000001")
    private val second = UUID.fromString("abcdef00-0000-4000-8000-000000000002")
    private val third = UUID.fromString("abcdef00-0000-4000-8000-000000000003")

    @Test fun `event receipts preserve ordered accepted duplicate and ignored identifiers`() {
        val receipt = WireEventReceipt(listOf(second, first), listOf(first), listOf(third))
        val json = """{"accepted_event_ids":["$second","${first.toString().uppercase()}"],"duplicate_event_ids":["$first"],"ignored_event_ids":["$third"],"future":true}"""
        assertEquals(receipt, RunWireCodec.decodeEventReceipt(json))
        assertEquals(receipt, RunWireCodec.decodeEventReceipt(RunWireCodec.encode(receipt)))
        val empty = WireEventReceipt(emptyList(), emptyList(), emptyList())
        assertEquals(empty, RunWireCodec.decodeEventReceipt(RunWireCodec.encode(empty)))
    }

    @Test fun `snapshot receipts preserve identifiers including empty ignored lists`() {
        val receipt = WireSnapshotReceipt(listOf(second, first), emptyList())
        val json = """{"accepted_run_ids":["$second","$first"],"ignored_run_ids":[],"future":null}"""
        assertEquals(receipt, RunWireCodec.decodeSnapshotReceipt(json))
        assertEquals(receipt, RunWireCodec.decodeSnapshotReceipt(RunWireCodec.encode(receipt)))
    }

    @Test fun `receipt arrays are required and reject wrong shape or coerced UUIDs`() {
        val invalidArrays = listOf("null", "{}", "[1]", "[true]", "[null]", "[\"1-1-1-1-1\"]", "[\" $first\"]")
        for (value in invalidArrays) {
            for (field in listOf("accepted_event_ids", "duplicate_event_ids", "ignored_event_ids")) {
                val fields = listOf("accepted_event_ids", "duplicate_event_ids", "ignored_event_ids").joinToString(",") {
                    "\"$it\":" + if (it == field) value else "[]"
                }
                assertSchema { RunWireCodec.decodeEventReceipt("{$fields}") }
            }
            for (field in listOf("accepted_run_ids", "ignored_run_ids")) {
                val fields = listOf("accepted_run_ids", "ignored_run_ids").joinToString(",") {
                    "\"$it\":" + if (it == field) value else "[]"
                }
                assertSchema { RunWireCodec.decodeSnapshotReceipt("{$fields}") }
            }
        }
        for (field in listOf("accepted_event_ids", "duplicate_event_ids", "ignored_event_ids")) {
            val fields = listOf("accepted_event_ids", "duplicate_event_ids", "ignored_event_ids").filter { it != field }
                .joinToString(",") { "\"$it\":[]" }
            assertSchema { RunWireCodec.decodeEventReceipt("{$fields}") }
        }
        for (source in listOf("{}", "{\"accepted_run_ids\":[]}", "{\"ignored_run_ids\":[]}", "[]", "null")) {
            assertSchema { RunWireCodec.decodeSnapshotReceipt(source) }
        }
    }

    private fun assertSchema(action: () -> Any) {
        val error = assertThrows(WireContractException::class.java) { action() }
        assertEquals(WireContractException.Kind.SCHEMA_VIOLATION, error.kind)
        assertEquals("SCHEMA_VIOLATION", error.message)
        assertNull(error.cause)
    }
}

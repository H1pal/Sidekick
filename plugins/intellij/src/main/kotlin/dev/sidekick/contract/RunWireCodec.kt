package dev.sidekick.contract

import com.google.gson.JsonArray
import com.google.gson.JsonElement
import com.google.gson.JsonNull
import com.google.gson.JsonObject
import com.google.gson.JsonParseException
import com.google.gson.JsonParser
import com.google.gson.JsonPrimitive
import com.google.gson.Strictness
import com.google.gson.stream.JsonReader
import com.google.gson.stream.JsonToken
import java.io.IOException
import java.io.StringReader
import java.util.UUID

/** Explicit mappings avoid reflection, constructor defaults and coercion at the wire boundary. */
object RunWireCodec {
    private val uuidPattern = Regex("[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}")

    fun decodeEventBatch(json: String): WireEventBatch {
        val root = parseRoot(json)
        val events = requiredArray(root, "events")
        schema(events.size() <= 50)
        return WireEventBatch(events.map { element ->
            val event = objectValue(element)
            val data = objectValue(required(event, "data"))
            val payload = when (string(required(event, "type"))) {
                "run.started" -> WireStartedData(
                    string(required(data, "display_name")), string(required(data, "runner")), string(required(data, "started_at"))
                )
                "run.finished" -> WireFinishedData(
                    status(required(data, "status")), string(required(data, "finished_at")),
                    nullable(required(data, "counts"))?.let(::decodeCounts),
                    nullable(required(data, "reason"))?.let { reason ->
                        val value = string(reason)
                        WireRunReason.entries.firstOrNull { it.value == value } ?: schemaFailure()
                    }
                )
                else -> schemaFailure()
            }
            WireRunEvent(
                uuid(required(event, "event_id")), uuid(required(event, "run_id")), uuid(required(event, "project_id")),
                integer(required(event, "sequence")), string(required(event, "occurred_at")), payload
            )
        }).also(RunWireValidation::validate)
    }

    fun decodeSnapshot(json: String): WireSnapshot {
        val root = parseRoot(json)
        val projects = requiredArray(root, "projects")
        val runs = requiredArray(root, "runs")
        schema(projects.size() <= 20 && runs.size() <= 200)
        return WireSnapshot(uuid(required(root, "snapshot_id")), projects.map {
            val project = objectValue(it)
            WireProject(uuid(required(project, "project_id")), string(required(project, "display_name")))
        }, runs.map {
            val run = objectValue(it)
            WireSnapshotEntry(
                uuid(required(run, "run_id")), uuid(required(run, "project_id")), string(required(run, "display_name")),
                integer(required(run, "sequence")), status(required(run, "status")), string(required(run, "started_at")),
                run["finished_at"]?.let(::nullable)?.let(::string), run["counts"]?.let(::nullable)?.let(::decodeCounts)
            )
        }).also(RunWireValidation::validate)
    }

    fun decodeEventReceipt(json: String): WireEventReceipt {
        val root = parseRoot(json)
        return WireEventReceipt(uuidList(root, "accepted_event_ids"), uuidList(root, "duplicate_event_ids"), uuidList(root, "ignored_event_ids"))
    }

    fun decodeSnapshotReceipt(json: String): WireSnapshotReceipt {
        val root = parseRoot(json)
        return WireSnapshotReceipt(uuidList(root, "accepted_run_ids"), uuidList(root, "ignored_run_ids"))
    }

    fun encode(batch: WireEventBatch): String {
        RunWireValidation.validate(batch)
        return obj("events" to array(batch.events.map(::encodeEvent))).toString()
    }

    fun encode(snapshot: WireSnapshot): String {
        RunWireValidation.validate(snapshot)
        return obj(
            "snapshot_id" to text(snapshot.snapshotId),
            "projects" to array(snapshot.projects.map { obj("project_id" to text(it.projectId), "display_name" to text(it.displayName)) }),
            "runs" to array(snapshot.runs.map { run -> obj(
                "run_id" to text(run.runId), "project_id" to text(run.projectId), "display_name" to text(run.displayName),
                "sequence" to JsonPrimitive(run.sequence), "status" to text(run.status.value), "started_at" to text(run.startedAt)
            ).apply {
                run.finishedAt?.let { addProperty("finished_at", it) }
                run.counts?.let { add("counts", encodeCounts(it)) }
            } })
        ).toString()
    }

    fun encode(receipt: WireEventReceipt): String = obj(
        "accepted_event_ids" to array(receipt.acceptedEventIds.map(::text)),
        "duplicate_event_ids" to array(receipt.duplicateEventIds.map(::text)),
        "ignored_event_ids" to array(receipt.ignoredEventIds.map(::text))
    ).toString()

    fun encode(receipt: WireSnapshotReceipt): String = obj(
        "accepted_run_ids" to array(receipt.acceptedRunIds.map(::text)),
        "ignored_run_ids" to array(receipt.ignoredRunIds.map(::text))
    ).toString()

    private fun encodeEvent(event: WireRunEvent): JsonObject {
        val (type, data) = when (val data = event.data) {
            is WireStartedData -> "run.started" to obj(
                "display_name" to text(data.displayName), "runner" to text(data.runner), "started_at" to text(data.startedAt)
            )
            is WireFinishedData -> "run.finished" to obj(
                "status" to text(data.status.value), "finished_at" to text(data.finishedAt),
                "counts" to (data.counts?.let(::encodeCounts) ?: JsonNull.INSTANCE),
                "reason" to (data.reason?.value?.let(::text) ?: JsonNull.INSTANCE)
            )
        }
        return obj(
            "event_id" to text(event.eventId), "run_id" to text(event.runId), "project_id" to text(event.projectId),
            "sequence" to JsonPrimitive(event.sequence), "occurred_at" to text(event.occurredAt), "type" to text(type), "data" to data
        )
    }

    private fun parseRoot(json: String): JsonObject {
        val element = try {
            JsonReader(StringReader(json)).use { reader ->
                reader.strictness = Strictness.STRICT
                if (reader.peek() == JsonToken.END_DOCUMENT) invalidJson()
                val parsed = JsonParser.parseReader(reader)
                if (reader.peek() != JsonToken.END_DOCUMENT) invalidJson()
                parsed
            }
        } catch (_: JsonParseException) {
            invalidJson()
        } catch (_: IOException) {
            invalidJson()
        }
        return objectValue(element)
    }

    private fun decodeCounts(element: JsonElement): WireCounts {
        val counts = objectValue(element)
        return WireCounts(
            integer(required(counts, "passed")), integer(required(counts, "failed")),
            integer(required(counts, "skipped")), integer(required(counts, "total"))
        )
    }

    private fun encodeCounts(counts: WireCounts) = obj(
        "passed" to JsonPrimitive(counts.passed), "failed" to JsonPrimitive(counts.failed),
        "skipped" to JsonPrimitive(counts.skipped), "total" to JsonPrimitive(counts.total)
    )

    private fun required(obj: JsonObject, key: String): JsonElement = obj[key] ?: schemaFailure()
    private fun nullable(element: JsonElement): JsonElement? = element.takeUnless(JsonElement::isJsonNull)
    private fun objectValue(element: JsonElement): JsonObject {
        schema(element.isJsonObject)
        return element.asJsonObject
    }
    private fun requiredArray(obj: JsonObject, key: String): JsonArray {
        val element = required(obj, key)
        schema(element.isJsonArray)
        return element.asJsonArray
    }
    private fun string(element: JsonElement): String {
        schema(element.isJsonPrimitive && element.asJsonPrimitive.isString)
        return element.asString
    }
    private fun integer(element: JsonElement): Long {
        schema(element.isJsonPrimitive && element.asJsonPrimitive.isNumber)
        return try {
            // Swift JSONDecoder accepts 1.0 and 1e0, but never truncates or rounds Int64.
            element.asBigDecimal.longValueExact()
        } catch (_: ArithmeticException) {
            schemaFailure()
        } catch (_: NumberFormatException) {
            schemaFailure()
        }
    }
    private fun uuid(element: JsonElement): UUID {
        val value = string(element)
        schema(uuidPattern.matches(value))
        return UUID.fromString(value)
    }
    private fun uuidList(root: JsonObject, key: String) = requiredArray(root, key).map(::uuid)
    private fun status(element: JsonElement): WireRunStatus {
        val value = string(element)
        return WireRunStatus.entries.firstOrNull { it.value == value } ?: schemaFailure()
    }
    private fun text(value: Any) = JsonPrimitive(value.toString())
    private fun obj(vararg values: Pair<String, JsonElement>) = JsonObject().apply { values.forEach { (key, value) -> add(key, value) } }
    private fun array(values: List<JsonElement>) = JsonArray().apply { values.forEach(::add) }
    private fun schema(valid: Boolean) { if (!valid) schemaFailure() }
    private fun schemaFailure(): Nothing = throw WireContractException(WireContractException.Kind.SCHEMA_VIOLATION)
    private fun invalidJson(): Nothing = throw WireContractException(WireContractException.Kind.INVALID_JSON)
}

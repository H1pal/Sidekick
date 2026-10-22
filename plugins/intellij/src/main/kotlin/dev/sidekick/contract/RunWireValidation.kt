package dev.sidekick.contract

import java.time.DateTimeException
import java.time.LocalDateTime

/** Stateless payload checks; ownership, event deduplication and sequencing belong to the server. */
internal object RunWireValidation {
    private val timestampPattern = Regex("[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\\.[0-9]+)?Z")

    fun validate(batch: WireEventBatch) {
        schema(batch.events.size <= 50)
        for (event in batch.events) {
            schema(event.sequence >= 1)
            timestamp(event.occurredAt)
            when (val data = event.data) {
                is WireStartedData -> {
                    schema(event.sequence == 1L && data.runner == "idea_junit")
                    name(data.displayName)
                    timestamp(data.startedAt)
                }
                is WireFinishedData -> {
                    schema(data.status != WireRunStatus.RUNNING)
                    timestamp(data.finishedAt)
                    counts(data.counts, data.status)
                }
            }
        }
    }

    fun validate(snapshot: WireSnapshot) {
        schema(snapshot.projects.size <= 20 && snapshot.runs.size <= 200)
        val projects = snapshot.projects.map { it.projectId }.toSet()
        schema(projects.size == snapshot.projects.size)
        schema(snapshot.runs.map { it.runId }.toSet().size == snapshot.runs.size)
        snapshot.projects.forEach { name(it.displayName) }
        for (run in snapshot.runs) {
            schema(run.sequence >= 1 && run.projectId in projects)
            name(run.displayName)
            timestamp(run.startedAt)
            if (run.status == WireRunStatus.RUNNING) {
                schema(run.finishedAt == null)
            } else {
                timestamp(run.finishedAt ?: fail())
            }
            counts(run.counts, run.status)
        }
    }

    private fun counts(counts: WireCounts?, status: WireRunStatus) {
        if (counts != null) {
            schema(counts.passed >= 0 && counts.failed >= 0 && counts.skipped >= 0 && counts.total >= 0)
            schema(counts.passed <= Long.MAX_VALUE - counts.failed)
            val first = counts.passed + counts.failed
            schema(first <= Long.MAX_VALUE - counts.skipped)
            schema(first + counts.skipped == counts.total)
        }
        if (status == WireRunStatus.PASSED) schema(counts != null && counts.passed >= 1 && counts.failed == 0L)
    }

    private fun name(value: String) {
        var index = 0
        var scalars = 0
        while (index < value.length) {
            val char = value[index]
            schema(char.code >= 32 && char.code !in 127..159)
            when {
                char.isHighSurrogate() -> {
                    schema(index + 1 < value.length && value[index + 1].isLowSurrogate())
                    index += 2
                }
                char.isLowSurrogate() -> fail()
                else -> index++
            }
            scalars++
            schema(scalars <= 120)
        }
        schema(scalars >= 1)
    }

    private fun timestamp(value: String) {
        schema(timestampPattern.matches(value))
        val year = value.substring(0, 4).toInt()
        schema(year >= 1)
        try {
            // Validate the proleptic Gregorian calendar without parsing or rounding the fraction.
            LocalDateTime.of(year, value.substring(5, 7).toInt(), value.substring(8, 10).toInt(),
                value.substring(11, 13).toInt(), value.substring(14, 16).toInt(), value.substring(17, 19).toInt())
        } catch (_: DateTimeException) {
            fail()
        }
    }

    private fun schema(valid: Boolean) { if (!valid) fail() }
    private fun fail(): Nothing = throw WireContractException(WireContractException.Kind.SCHEMA_VIOLATION)
}

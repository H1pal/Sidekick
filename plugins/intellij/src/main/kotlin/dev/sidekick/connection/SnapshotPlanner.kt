package dev.sidekick.connection

import dev.sidekick.contract.*
import dev.sidekick.core.RunState
import java.util.UUID

/** Only transmission history is reduced. Active runs must all fit, or the caller pauses explicitly. */
internal object SnapshotPlanner {
    private const val MAX_BYTES = 65536
    fun activeFits(projects: List<WireProject>, observations: List<RunObservation>): Boolean {
        val active = observations.filter { it.state == RunState.RUNNING }
        if (active.size > 200) return false
        return fits(WireSnapshot(UUID(0, 0), projects, active.map(RunWireMapper::snapshot)))
    }
    fun capture(id: UUID, projects: List<WireProject>, observations: List<RunObservation>): WireSnapshot {
        val active = observations.filter { it.state == RunState.RUNNING }.map(RunWireMapper::snapshot)
        val completed = observations.filter { it.state != RunState.RUNNING }.map(RunWireMapper::snapshot)
        require(active.size <= 200)
        fun candidate(count: Int) = WireSnapshot(id, projects, active + completed.takeLast(count))
        require(fits(candidate(0)))
        var low = 0
        var high = minOf(200 - active.size, completed.size)
        while (low < high) {
            val count = (low + high + 1) / 2
            if (fits(candidate(count))) low = count else high = count - 1
        }
        return candidate(low)
    }
    private fun fits(snapshot: WireSnapshot): Boolean =
        RunWireCodec.encode(snapshot).toByteArray(Charsets.UTF_8).size <= MAX_BYTES
}

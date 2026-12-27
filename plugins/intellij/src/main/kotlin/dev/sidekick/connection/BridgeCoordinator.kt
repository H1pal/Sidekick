package dev.sidekick.connection

import dev.sidekick.contract.*
import dev.sidekick.transport.*
import kotlinx.coroutines.*
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import java.util.UUID
import java.util.concurrent.atomic.AtomicReference

interface CoordinatorPeer : AutoCloseable {
    suspend fun health(): BridgeHealth
    suspend fun register(request: BridgeRegistration, key: String): BridgeSession
    suspend fun heartbeat(sessionId: UUID)
    suspend fun snapshot(sessionId: UUID, snapshot: WireSnapshot): WireSnapshotReceipt
    suspend fun events(sessionId: UUID, batch: WireEventBatch): WireEventReceipt
}
fun interface CoordinatorPeerFactory { suspend fun open(): CoordinatorPeer }
enum class ConnectionStatus(val text: String) {
    CONNECTING("연결 중"), CONNECTED("연결됨"), DISCONNECTED("연결이 끊겼습니다"),
    AUTHENTICATION_REQUIRED("인증 토큰을 확인해 주세요"), INCOMPATIBLE("앱과 플러그인의 호환성을 확인해 주세요"),
    CAPACITY("실행 중인 테스트가 많아 전송을 잠시 멈췄습니다")
}

/** No suspending call, credential access or IDE callback runs inside lock. */
class BridgeCoordinator(private val factory: CoordinatorPeerFactory,
    private val registration: BridgeRegistration,
    private val now: () -> Long = { System.nanoTime() / 1_000_000 },
    private val jitter: () -> Long = { (Math.random() * 251).toLong() }) : AutoCloseable {
    private data class Queued(val ordinal: Long, val at: Long, val event: WireRunEvent)
    private data class Work(val kind: Kind, val generation: Long, val revision: Long,
        val peer: CoordinatorPeer?, val session: UUID?, val key: String,
        val snapshot: WireSnapshot? = null, val batch: WireEventBatch? = null, val barrier: Long = 0)
    private enum class Kind { OPEN, REGISTER, SNAPSHOT, EVENTS, HEARTBEAT }
    private val lock = Any()
    private val stepMutex = Mutex()
    private val wake = Channel<Unit>(Channel.CONFLATED)
    private val projects = LinkedHashMap<UUID, WireProject>()
    private val runs = LinkedHashMap<UUID, RunObservation>()
    private val pending = ArrayDeque<Queued>()
    private var ordinal = 0L
    private var generation = 0L
    private var revision = 0L
    private var peer: CoordinatorPeer? = null
    private var session: BridgeSession? = null
    private var active: Deferred<Any?>? = null
    private var registrationKey = UUID.randomUUID().toString()
    private var snapshotRetry: Work? = null
    private var eventRetry: Work? = null
    private var snapshotNeeded = true
    private var closed = false
    private var stopped = false
    private var dataFailures = 0
    private var heartbeatFailures = 0
    private var dataAt = Long.MIN_VALUE
    private var capacityPaused = false
    private var heartbeatAt = Long.MAX_VALUE
    private var heartbeatAck = 0L
    private var connectionStatus = ConnectionStatus.DISCONNECTED

    fun setProject(projectId: UUID, name: String, enabled: Boolean, initial: List<RunObservation> = emptyList()): Boolean {
        var cancel: Deferred<Any?>? = null
        var closePeer: CoordinatorPeer? = null
        val accepted = synchronized(lock) {
            if (closed || (enabled && projectId !in projects && projects.size >= 20)) false
            else {
                if (enabled) {
                    projects[projectId] = WireProject(projectId, RunWireMapper.name(name))
                    initial.filter { it.key.projectId == projectId }.forEach { runs[it.key.runId] = it }
                    trimRuns()
                } else {
                    projects.remove(projectId)
                    runs.entries.removeIf { it.value.key.projectId == projectId }
                    pending.removeAll { it.event.projectId == projectId }
                    // Cancel a captured old payload and reject its late receipt. Never restore it on retry.
                    generation++
                    cancel = active
                    if (projects.isEmpty() && session == null) {
                        closePeer = peer; peer = null
                        registrationKey = UUID.randomUUID().toString()
                        capacityPaused = false
                        connectionStatus = ConnectionStatus.DISCONNECTED
                    }
                }
                revision++
                snapshotNeeded = true
                snapshotRetry = null
                eventRetry = null
                dataAt = Long.MIN_VALUE
                true
            }
        }
        cancel?.cancel()
        closePeer?.close()
        wake.trySend(Unit)
        return accepted
    }

    fun observe(run: RunObservation) {
        synchronized(lock) {
            if (closed || run.key.projectId !in projects) return
            val previous = runs[run.key.runId]
            if (previous == run || previous?.finishedAt != null) return
            if (run.finishedAt != null) runs.remove(run.key.runId) // completion order, not start order
            runs[run.key.runId] = run
            trimRuns()
            pending.addLast(Queued(++ordinal, now(), RunWireMapper.event(run, UUID.randomUUID())))
            if (pending.size > 200) resync()
        }
        wake.trySend(Unit)
    }

    private fun trimRuns() {
        while (runs.size > 200) {
            val entry = runs.entries.firstOrNull { it.value.finishedAt != null } ?: break
            runs.remove(entry.key)
        }
    }
    private fun resync() {
        revision++
        pending.clear()
        snapshotNeeded = true
        snapshotRetry = null
        eventRetry = null
    }

    fun credentialsChanged() = resetCredentials(false)
    fun pauseForCredentials() = resetCredentials(true)
    fun credentialsUnavailable() {
        resetCredentials(true)
        synchronized(lock) { connectionStatus = ConnectionStatus.AUTHENTICATION_REQUIRED }
    }
    private fun resetCredentials(pause: Boolean) {
        val old = synchronized(lock) {
            if (closed) return
            generation++
            val old = peer to active
            peer = null; session = null; stopped = pause; dataFailures = 0; heartbeatFailures = 0; dataAt = Long.MIN_VALUE
            registrationKey = UUID.randomUUID().toString()
            heartbeatAt = Long.MAX_VALUE
            resync()
            connectionStatus = ConnectionStatus.CONNECTING
            old
        }
        old.second?.cancel()
        old.first?.close()
        wake.trySend(Unit)
    }

    fun status(): ConnectionStatus = synchronized(lock) {
        when {
            stopped || session == null -> connectionStatus
            now() - heartbeatAck >= 45000 -> ConnectionStatus.DISCONNECTED
            capacityPaused -> ConnectionStatus.CAPACITY
            else -> connectionStatus
        }
    }

    /** One serialized RPC; exposed separately so monotonic scheduling can be tested without sleeping. */
    suspend fun step(): Boolean = stepMutex.withLock {
        val work = synchronized(lock) { next() } ?: return@withLock false
        supervisorScope {
            val candidate = AtomicReference<CoordinatorPeer?>()
            val call = async(start = CoroutineStart.LAZY) { perform(work, candidate) }
            val valid = synchronized(lock) {
                if (closed || generation != work.generation) false else { active = call; true }
            }
            if (!valid) { call.cancel(); return@supervisorScope }
            try {
                val result = call.await()
                val discarded = synchronized(lock) {
                    if (closed || generation != work.generation) null
                    else {
                        val previous = commit(work, result)
                        if (work.kind == Kind.OPEN) candidate.set(null)
                        previous
                    }
                }
                discarded?.close()
            } catch (error: com.intellij.openapi.progress.ProcessCanceledException) { throw error }
            catch (error: CancellationException) {
                currentCoroutineContext().ensureActive()
                if (synchronized(lock) { !closed && generation == work.generation }) throw error
                // A membership/credential change canceled only this RPC, not the service's injected scope.
            } catch (error: Exception) {
                if (error is com.intellij.openapi.diagnostic.ControlFlowException) throw error
                var discard: CoordinatorPeer? = null
                synchronized(lock) {
                    if (!closed && generation == work.generation) {
                        discard = failed(work, error as? BridgeClientException
                            ?: BridgeClientException(BridgeFailure.IO_FAILURE, RetryAction.TRANSIENT))
                    }
                }
                discard?.close()
            } finally {
                synchronized(lock) { if (active === call) active = null }
                candidate.getAndSet(null)?.close()
            }
        }
        true
    }

    private fun next(): Work? {
        if (closed || stopped) return null
        if (pending.firstOrNull()?.let { now() - it.at >= 300000 } == true) resync()
        if (projects.isEmpty() && session == null) return null
        val base = Work(Kind.OPEN, generation, revision, peer, session?.sessionId, registrationKey)
        if (session != null) {
            val fits = SnapshotPlanner.activeFits(projects.values.toList(), runs.values.toList())
            if (!fits) {
                capacityPaused = true
                snapshotNeeded = true
                snapshotRetry = null
                eventRetry = null
            } else if (capacityPaused) {
                capacityPaused = false
                resync()
                dataAt = Long.MIN_VALUE
            }
            if (now() >= heartbeatAt) return base.copy(kind = Kind.HEARTBEAT)
            if (capacityPaused) return null
        }
        if (now() < dataAt) return null
        if (peer == null) return base
        if (session == null) return base.copy(kind = Kind.REGISTER)
        if (snapshotNeeded) {
            return snapshotRetry ?: base.copy(kind = Kind.SNAPSHOT, revision = revision,
                snapshot = SnapshotPlanner.capture(UUID.randomUUID(), projects.values.toList(), runs.values.toList()),
                barrier = ordinal).also { snapshotRetry = it }
        }
        if (pending.isNotEmpty()) {
            return eventRetry ?: base.copy(kind = Kind.EVENTS,
                batch = WireEventBatch(pending.take(50).map { it.event })).also { eventRetry = it }
        }
        return null
    }

    private suspend fun perform(work: Work, candidate: AtomicReference<CoordinatorPeer?>): Any? = when (work.kind) {
        Kind.OPEN -> {
            val opened = factory.open()
            candidate.set(opened)
            try {
                currentCoroutineContext().ensureActive()
                opened.health()
                currentCoroutineContext().ensureActive()
                opened
            } catch (error: Throwable) {
                // A canceled step may finish cleanup before the factory returns.
                candidate.getAndSet(null)?.close()
                throw error
            }
        }
        Kind.REGISTER -> requireNotNull(work.peer).register(registration, work.key)
        Kind.HEARTBEAT -> requireNotNull(work.peer).heartbeat(requireNotNull(work.session))
        Kind.SNAPSHOT -> requireNotNull(work.peer).snapshot(requireNotNull(work.session), requireNotNull(work.snapshot)).also { receipt ->
            val ids = receipt.acceptedRunIds + receipt.ignoredRunIds
            if (ids.size != ids.toSet().size || ids.toSet() != work.snapshot.runs.map { it.runId }.toSet()) invalidReceipt()
        }
        Kind.EVENTS -> requireNotNull(work.peer).events(requireNotNull(work.session), requireNotNull(work.batch)).also { receipt ->
            val ids = receipt.acceptedEventIds + receipt.duplicateEventIds + receipt.ignoredEventIds
            if (ids.size != ids.toSet().size || ids.toSet() != work.batch.events.map { it.eventId }.toSet()) invalidReceipt()
        }
    }
    private fun invalidReceipt(): Nothing = throw BridgeClientException(BridgeFailure.INVALID_RESPONSE)

    private fun commit(work: Work, result: Any?): CoordinatorPeer? {
        if (work.kind == Kind.HEARTBEAT) heartbeatFailures = 0 else dataFailures = 0
        when (work.kind) {
            Kind.OPEN -> { peer = result as CoordinatorPeer; connectionStatus = ConnectionStatus.CONNECTING; dataAt = Long.MIN_VALUE }
            Kind.REGISTER -> {
                session = result as BridgeSession; heartbeatAck = now(); heartbeatAt = due(15000)
                snapshotNeeded = true; snapshotRetry = null; dataAt = Long.MIN_VALUE
            }
            Kind.HEARTBEAT -> {
                heartbeatAck = now(); heartbeatAt = due(15000)
                if (!snapshotNeeded && !capacityPaused) connectionStatus = ConnectionStatus.CONNECTED
            }
            Kind.SNAPSHOT -> {
                pending.removeAll { it.ordinal <= work.barrier }
                if (revision == work.revision) snapshotNeeded = false
                if (snapshotRetry === work) snapshotRetry = null
                dataAt = Long.MIN_VALUE
                connectionStatus = ConnectionStatus.CONNECTED
                if (projects.isEmpty()) {
                    val previous = peer
                    peer = null; session = null; heartbeatAt = Long.MAX_VALUE
                    registrationKey = UUID.randomUUID().toString()
                    connectionStatus = ConnectionStatus.DISCONNECTED
                    return previous
                }
            }
            Kind.EVENTS -> {
                val acknowledged = requireNotNull(work.batch).events.map { it.eventId }.toSet()
                pending.removeAll { it.event.eventId in acknowledged }
                if (eventRetry === work) eventRetry = null
                dataAt = Long.MIN_VALUE
            }
        }
        return null
    }

    private fun failed(work: Work, error: BridgeClientException): CoordinatorPeer? {
        when (error.retry) {
            RetryAction.AUTHENTICATE -> { stopped = true; connectionStatus = ConnectionStatus.AUTHENTICATION_REQUIRED }
            RetryAction.REGISTER, RetryAction.REDISCOVER -> {
                val previous = peer
                peer = null; session = null; registrationKey = UUID.randomUUID().toString()
                heartbeatAt = Long.MAX_VALUE; heartbeatFailures = 0; resync()
                if (error.retry == RetryAction.REDISCOVER) {
                    dataAt = due(retryDelay(dataFailures))
                    dataFailures = (dataFailures + 1).coerceAtMost(6)
                } else { dataAt = Long.MIN_VALUE; dataFailures = 0 }
                connectionStatus = ConnectionStatus.CONNECTING
                return previous
            }
            RetryAction.RESYNC -> { resync(); dataAt = Long.MIN_VALUE }
            RetryAction.TRANSIENT, RetryAction.RATE_LIMITED -> {
                val failures = if (work.kind == Kind.HEARTBEAT) heartbeatFailures else dataFailures
                val delay = if (error.retry == RetryAction.RATE_LIMITED && error.retryAfterSeconds != null)
                    error.retryAfterSeconds.coerceAtMost(Long.MAX_VALUE / 1000) * 1000
                else retryDelay(failures)
                if (work.kind == Kind.HEARTBEAT) {
                    heartbeatFailures = (failures + 1).coerceAtMost(6); heartbeatAt = due(delay)
                } else { dataFailures = (failures + 1).coerceAtMost(6); dataAt = due(delay) }
                connectionStatus = ConnectionStatus.DISCONNECTED
            }
            RetryAction.STOP -> {
                stopped = true
                connectionStatus = when (error.code) {
                    BridgeFailure.INVALID_TOKEN, BridgeFailure.CREDENTIALS_UNAVAILABLE -> ConnectionStatus.AUTHENTICATION_REQUIRED
                    BridgeFailure.PROTOCOL_MISMATCH, BridgeFailure.UNSUPPORTED_PLATFORM -> ConnectionStatus.INCOMPATIBLE
                    else -> ConnectionStatus.DISCONNECTED
                }
            }
        }
        return null
    }
    private fun retryDelay(failures: Int): Long =
        longArrayOf(1000,2000,4000,8000,16000,30000)[failures.coerceAtMost(5)] + jitter().coerceIn(0,250)
    private fun due(delay: Long): Long = now().let { if (it > Long.MAX_VALUE - delay) Long.MAX_VALUE else it + delay }

    suspend fun run() {
        try {
            while (currentCoroutineContext().isActive && synchronized(lock) { !closed }) {
                if (step()) continue
                val wait = synchronized(lock) {
                    val deadline = if (closed || stopped || (projects.isEmpty() && session == null)) Long.MAX_VALUE
                        else minOf(if (!capacityPaused && (snapshotNeeded || pending.isNotEmpty() || session == null)) dataAt else Long.MAX_VALUE, heartbeatAt)
                    if (deadline == Long.MAX_VALUE) 60000L else (deadline - now()).coerceIn(1,60000)
                }
                withTimeoutOrNull(wait) { wake.receive() }
            }
        } finally { close() }
    }
    override fun close() {
        val old = synchronized(lock) {
            if (closed) return
            closed = true; generation++; capacityPaused = false
            val old = peer to active
            peer = null; session = null; projects.clear(); runs.clear(); pending.clear()
            snapshotRetry = null; eventRetry = null
            connectionStatus = ConnectionStatus.DISCONNECTED
            old
        }
        old.second?.cancel()
        old.first?.close()
        wake.trySend(Unit)
    }
}

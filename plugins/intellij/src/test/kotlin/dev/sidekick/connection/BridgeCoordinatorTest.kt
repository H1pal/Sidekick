package dev.sidekick.connection

import dev.sidekick.core.*
import dev.sidekick.contract.*
import dev.sidekick.transport.*
import kotlinx.coroutines.*
import org.junit.Assert.*
import org.junit.Test
import java.util.UUID

class BridgeCoordinatorTest {
    private val project = UUID.randomUUID()
    private val other = UUID.randomUUID()
    private fun observation(id: UUID = UUID.randomUUID(), state: RunState = RunState.RUNNING, projectId: UUID = project) =
        RunObservation(RunKey(projectId, UUID.randomUUID(), id), "JUnit", "2026-10-24T01:02:03Z",
            if (state == RunState.RUNNING) null else "2026-10-24T01:02:04Z", state, null, null)
    private class Time { var value=0L }
    private fun coordinator(peer: Peer, time: Time = Time()): BridgeCoordinator = BridgeCoordinator(CoordinatorPeerFactory { peer },
        BridgeRegistration(UUID.randomUUID(), "0.1", "262", capabilities=listOf(BridgeCapability.JUNIT_STATUS)), {time.value}, {0})
    private suspend fun connected(c: BridgeCoordinator) { repeat(3) { assertTrue(c.step()) }; assertEquals(ConnectionStatus.CONNECTED,c.status()) }

    @Test fun `disabled projects produce no network and two opted projects share a session`() = runBlocking<Unit> {
        val peer=Peer(); val c=coordinator(peer)
        c.observe(observation()); assertFalse(c.step()); assertTrue(peer.calls.isEmpty())
        c.setProject(project,"one",true,listOf(observation()))
        c.setProject(other,"two",true,listOf(observation(projectId=other)))
        connected(c)
        assertEquals(listOf("health","register","snapshot"),peer.calls)
        assertEquals(setOf(project,other),peer.snapshots.single().projects.map{it.projectId}.toSet())
        assertEquals(listOf(BridgeCapability.JUNIT_STATUS),peer.registrations.single().first.capabilities)
    }
    @Test fun `events arriving during captured snapshot survive its receipt`() = runBlocking<Unit> {
        val peer=Peer();val c=coordinator(peer); val start=observation()
        c.setProject(project,"one",true,listOf(start));c.step();c.step()
        peer.beforeSnapshot={ c.observe(start.copy(state=RunState.UNKNOWN,finishedAt="2026-10-24T01:02:04Z")) }
        assertTrue(c.step());assertTrue(c.step())
        assertEquals(WireRunStatus.RUNNING,peer.snapshots.single().runs.single().status)
        assertEquals(2L,peer.batches.single().events.single().sequence)
    }
    @Test fun `lost registration snapshot and event replies preserve identities across retry`() = runBlocking<Unit> {
        val time=Time();val peer=Peer();val c=coordinator(peer,time)
        c.setProject(project,"one",true);c.step()
        peer.failure=BridgeClientException(BridgeFailure.IO_FAILURE,RetryAction.TRANSIENT);c.step()
        val registration=peer.registrations.single();time.value=1000;c.step()
        assertEquals(registration,peer.registrations.last())
        peer.failure=BridgeClientException(BridgeFailure.IO_FAILURE,RetryAction.TRANSIENT);c.step()
        val snapshot=peer.snapshots.single();time.value=2000;c.step();assertEquals(snapshot,peer.snapshots.last())
        c.observe(observation());peer.failure=BridgeClientException(BridgeFailure.IO_FAILURE,RetryAction.TRANSIENT);c.step()
        val batch=peer.batches.single();time.value=3000;c.step();assertEquals(batch,peer.batches.last())
    }
    @Test fun `heartbeat is scheduled while events wait through exponential backoff`() = runBlocking<Unit> {
        val time=Time();val peer=Peer();val c=coordinator(peer,time);c.setProject(project,"one",true);connected(c)
        c.observe(observation())
        for (value in listOf(0L,1000L,3000L,7000L)) { time.value=value;peer.failure=BridgeClientException(BridgeFailure.IO_FAILURE,RetryAction.TRANSIENT);assertTrue(c.step()) }
        time.value=15000;assertTrue(c.step());assertEquals("heartbeat",peer.calls.last())
        assertEquals(ConnectionStatus.CONNECTED,c.status())
    }
    @Test fun `queue overflow and five minute expiry recover with current snapshot`() = runBlocking<Unit> {
        val time=Time();val peer=Peer();val c=coordinator(peer,time);c.setProject(project,"one",true);connected(c)
        repeat(201){c.observe(observation(state=RunState.UNKNOWN))};assertTrue(c.step());assertEquals("snapshot",peer.calls.last())
        assertTrue(peer.snapshots.last().runs.size<=200)
        c.observe(observation());time.value=300001;c.step();c.step();assertEquals("snapshot",peer.calls.last())
    }
    @Test fun `auth failure stops until configuration changes and expiration registers anew`() = runBlocking<Unit> {
        val peer=Peer();val c=coordinator(peer);c.setProject(project,"one",true);connected(c)
        c.observe(observation());peer.failure=BridgeClientException(BridgeFailure.HTTP_ERROR,RetryAction.AUTHENTICATE,401);c.step()
        assertEquals(ConnectionStatus.AUTHENTICATION_REQUIRED,c.status());assertFalse(c.step())
        c.credentialsChanged();connected(c)
        val oldKey=peer.registrations.last().second
        c.observe(observation());peer.failure=BridgeClientException(BridgeFailure.HTTP_ERROR,RetryAction.REGISTER,410);c.step()
        connected(c);assertNotEquals(oldKey,peer.registrations.last().second)
    }
    @Test fun `optout during a late snapshot receipt cannot resurrect removed projects or queued events`() = runBlocking<Unit> {
        val peer=Peer();val c=coordinator(peer);c.setProject(project,"one",true,listOf(observation()));c.step();c.step()
        peer.beforeSnapshot={ c.setProject(project,"one",false) }
        c.step();c.step()
        assertTrue(peer.snapshots.last().projects.isEmpty());assertTrue(peer.snapshots.last().runs.isEmpty())
        assertTrue(peer.batches.isEmpty());assertFalse(c.step())
    }
    @Test fun `token replacement during delayed registration rejects old session receipt`() = runBlocking<Unit> {
        val peer=Peer();val c=coordinator(peer);c.setProject(project,"one",true);c.step()
        peer.beforeRegister={ c.credentialsChanged() };c.step();connected(c)
        assertEquals(2,peer.registrations.size);assertNotEquals(peer.registrations[0].second,peer.registrations[1].second)
        assertEquals(2,peer.calls.count{it=="health"})
    }
    @Test fun `resync and changed server enforce snapshot or full rediscovery respectively`() = runBlocking<Unit> {
        val time=Time();val peer=Peer();val c=coordinator(peer,time);c.setProject(project,"one",true);connected(c)
        c.observe(observation());peer.failure=BridgeClientException(BridgeFailure.HTTP_ERROR,RetryAction.RESYNC,409);c.step();c.step()
        assertEquals("snapshot",peer.calls.last())
        c.observe(observation());peer.failure=BridgeClientException(BridgeFailure.SERVER_INSTANCE_CHANGED,RetryAction.REDISCOVER);c.step();assertFalse(c.step());time.value=1000;connected(c)
        assertEquals(2,peer.calls.count{it=="health"})
    }
    @Test fun `closing cancels active work without canceling the caller scope`() = runBlocking<Unit> {
        val peer=Peer();val c=coordinator(peer);c.setProject(project,"one",true)
        val entered=CompletableDeferred<Unit>();peer.healthBlock={entered.complete(Unit);awaitCancellation()}
        val work=async { c.step() };entered.await();c.close();work.await()
        assertTrue(isActive);assertEquals(1, peer.closeCount);assertFalse(c.step())
    }

    @Test fun `failed health closes the unaccepted peer once`() = runBlocking<Unit> {
        val peer = Peer()
        val c = coordinator(peer)
        c.setProject(project, "one", true)
        peer.failure = BridgeClientException(BridgeFailure.IO_FAILURE, RetryAction.TRANSIENT)

        assertTrue(c.step())
        assertEquals(ConnectionStatus.DISCONNECTED, c.status())
        assertFalse(c.step())
        c.close()
        assertEquals(1, peer.closeCount)
    }

    @Test fun `obsolete successful open closes the unaccepted peer once`() = runBlocking<Unit> {
        val peer = Peer()
        val c = coordinator(peer)
        c.setProject(project, "one", true)
        // Queue the opt-out ahead of the step's continuation after a successful health reply.
        peer.healthBlock = { launch { c.setProject(project, "one", false) } }

        assertTrue(c.step())
        assertFalse(c.step())
        c.close()
        assertEquals(1, peer.closeCount)
    }

    @Test fun `parent cancellation closes a peer returned late by the factory`() = runBlocking<Unit> {
        val peer = Peer()
        val entered = CompletableDeferred<Unit>()
        val finishOpen = CompletableDeferred<Unit>()
        val c = BridgeCoordinator(CoordinatorPeerFactory {
            withContext(NonCancellable) {
                entered.complete(Unit)
                finishOpen.await()
            }
            peer
        }, BridgeRegistration(UUID.randomUUID(), "0.1", "262"))
        c.setProject(project, "one", true)

        val work = launch { c.step() }
        entered.await()
        work.cancel()
        yield()
        finishOpen.complete(Unit)
        work.join()
        c.close()
        assertEquals(1, peer.closeCount)
        assertTrue(peer.calls.isEmpty())
    }

    @Test fun `SDK process cancellation is never converted into a retry`() = runBlocking<Unit> {
        val peer=Peer();val c=coordinator(peer);c.setProject(project,"one",true)
        peer.healthBlock={throw com.intellij.openapi.progress.ProcessCanceledException()}
        assertTrue(runCatching { c.step() }.exceptionOrNull() is com.intellij.openapi.progress.ProcessCanceledException)
        c.close()
    }
    @Test fun `last project optout publishes empty membership and closes transport`() = runBlocking<Unit> {
        val time=Time();val peer=Peer();val c=coordinator(peer,time);c.setProject(project,"one",true);connected(c)
        c.setProject(project,"one",false);assertTrue(c.step())
        assertTrue(peer.snapshots.last().projects.isEmpty());assertTrue(peer.closed)
        time.value=60000;assertFalse(c.step());assertEquals(ConnectionStatus.DISCONNECTED,c.status())
    }
    @Test fun `rate limit preserves its batch while heartbeat remains independently due`() = runBlocking<Unit> {
        val time=Time();val peer=Peer();val c=coordinator(peer,time);c.setProject(project,"one",true);connected(c)
        c.observe(observation());peer.failure=BridgeClientException(BridgeFailure.HTTP_ERROR,RetryAction.RATE_LIMITED,429,30)
        c.step();val batch=peer.batches.single();time.value=1000;assertFalse(c.step())
        time.value=15000;c.step();assertEquals("heartbeat",peer.calls.last());assertFalse(c.step())
        time.value=30000;c.step();c.step();assertEquals(batch,peer.batches.last())
    }
    @Test fun `no acknowledgement for forty five seconds is shown as disconnected`() = runBlocking<Unit> {
        val time=Time();val peer=Peer();val c=coordinator(peer,time);c.setProject(project,"one",true);connected(c)
        time.value=45000;assertEquals(ConnectionStatus.DISCONNECTED,c.status())
    }

    @Test fun `capacity yields to an expired heartbeat and reconnecting until a session is healthy`() = runBlocking<Unit> {
        val time = Time()
        val peer = Peer()
        val c = coordinator(peer, time)
        c.setProject(project, "one", true)
        connected(c)
        repeat(201) { c.observe(observation()) }
        assertFalse(c.step())

        time.value = 44999
        assertEquals(ConnectionStatus.CAPACITY, c.status())
        time.value = 45000
        assertEquals(ConnectionStatus.DISCONNECTED, c.status())
        assertTrue(c.step())
        assertEquals("heartbeat", peer.calls.last())
        assertEquals(ConnectionStatus.CAPACITY, c.status())

        c.credentialsChanged()
        assertEquals(ConnectionStatus.CONNECTING, c.status())
    }

    @Test fun `two hundred one active runs are preserved and capacity resumes after completion`() = runBlocking<Unit> {
        val peer=Peer();val c=coordinator(peer);c.setProject(project,"one",true);connected(c)
        val active=List(201){observation()};active.forEach(c::observe)
        assertFalse(c.step());assertEquals(ConnectionStatus.CAPACITY,c.status());assertTrue(peer.batches.isEmpty())
        c.observe(active.first().copy(state=RunState.UNKNOWN,finishedAt="2026-10-24T01:02:04Z"))
        assertTrue(c.step());assertEquals("snapshot",peer.calls.last())
        assertEquals(active.drop(1).map{it.key.runId}.toSet(),peer.snapshots.last().runs.map{it.runId}.toSet())
        assertEquals(ConnectionStatus.CONNECTED,c.status());assertFalse(c.step())
    }
    @Test fun `large completed history shrinks by encoded bytes while every active run remains`() = runBlocking<Unit> {
        val peer=Peer();val c=coordinator(peer)
        val active=List(2){observation().copy(displayName="🐾".repeat(120))}
        val completed=List(198){observation(state=RunState.UNKNOWN).copy(displayName="🐾".repeat(120))}
        c.setProject(project,"🐾".repeat(120),true,active+completed);connected(c)
        val snapshot=peer.snapshots.single()
        assertTrue(RunWireCodec.encode(snapshot).toByteArray(Charsets.UTF_8).size<=65536)
        assertTrue(snapshot.runs.map{it.runId}.containsAll(active.map{it.key.runId}))
        assertTrue(snapshot.runs.size<200)
        assertEquals(completed.last().key.runId,snapshot.runs.last().runId)
    }
    @Test fun `active bytes alone over capacity pause clearly and recover after optout`() = runBlocking<Unit> {
        val peer=Peer();val c=coordinator(peer)
        c.setProject(project,"one",true,List(100){observation().copy(displayName="🐾".repeat(120))})
        c.step();c.step();assertFalse(c.step());assertEquals(ConnectionStatus.CAPACITY,c.status())
        assertTrue(peer.snapshots.isEmpty())
        c.setProject(project,"one",false);c.step();assertTrue(peer.snapshots.last().projects.isEmpty())
    }

    @Test fun `monotonic clock origin may be negative without delaying first connection`() = runBlocking<Unit> {
        val time=Time();time.value=-100000;val peer=Peer();val c=coordinator(peer,time)
        c.setProject(project,"one",true);connected(c)
    }
    @Test fun `maximum sized event batch fits the HTTP byte boundary`() {
        val events=List(50){RunWireMapper.event(observation().copy(displayName="🐾".repeat(120)),UUID.randomUUID())}
        assertTrue(RunWireCodec.encode(WireEventBatch(events)).toByteArray(Charsets.UTF_8).size<=65536)
    }

    @Test fun `unavailable discovery is retried with bounded backoff rather than spinning`() = runBlocking<Unit> {
        val time=Time();var opens=0
        val c=BridgeCoordinator(CoordinatorPeerFactory {opens++;throw BridgeClientException(BridgeFailure.DISCOVERY_UNAVAILABLE,RetryAction.REDISCOVER)},
            BridgeRegistration(UUID.randomUUID(),"0.1","262"),{time.value},{0})
        c.setProject(project,"one",true);assertTrue(c.step());assertFalse(c.step());assertEquals(1,opens)
        time.value=1000;assertTrue(c.step());assertEquals(2,opens)
        time.value=2000;assertFalse(c.step());time.value=3000;assertTrue(c.step());assertEquals(3,opens)
        c.close()
    }
    @Test fun `closing a capacity paused connection reports disconnected immediately`() = runBlocking<Unit> {
        val peer=Peer();val c=coordinator(peer);c.setProject(project,"one",true,List(201){observation()})
        c.step();c.step();c.step();assertEquals(ConnectionStatus.CAPACITY,c.status())
        c.close();assertEquals(ConnectionStatus.DISCONNECTED,c.status())
    }

    @Test fun `last project closes its client even when registration receipt has not arrived`() = runBlocking<Unit> {
        val peer=Peer();val c=coordinator(peer);c.setProject(project,"one",true);c.step()
        peer.beforeRegister={c.setProject(project,"one",false)};c.step()
        assertTrue(peer.closed);assertFalse(c.step());assertEquals(ConnectionStatus.DISCONNECTED,c.status())
    }

    private class Peer : CoordinatorPeer {
        val calls=mutableListOf<String>();val snapshots=mutableListOf<WireSnapshot>();val batches=mutableListOf<WireEventBatch>()
        val registrations=mutableListOf<Pair<BridgeRegistration,String>>()
        val server=UUID.randomUUID();val session=BridgeSession(UUID.randomUUID(),UUID.randomUUID(),server,15,45)
        var failure:BridgeClientException?=null
        var closeCount = 0
            private set
        val closed get() = closeCount > 0
        var beforeSnapshot:(()->Unit)?=null;var beforeRegister:(()->Unit)?=null
        var healthBlock:(suspend ()->Unit)?=null
        private fun fail(){failure?.also{failure=null;throw it}}
        override suspend fun health():BridgeHealth{calls+="health";healthBlock?.invoke();fail();return BridgeHealth(1,server,"0.1")}
        override suspend fun register(request:BridgeRegistration,key:String):BridgeSession{calls+="register";registrations+=request to key;val action=beforeRegister;beforeRegister=null;action?.invoke();fail();return session}
        override suspend fun heartbeat(sessionId:UUID){calls+="heartbeat";fail()}
        override suspend fun snapshot(sessionId:UUID,snapshot:WireSnapshot):WireSnapshotReceipt{calls+="snapshot";snapshots+=snapshot;val action=beforeSnapshot;beforeSnapshot=null;action?.invoke();fail();return WireSnapshotReceipt(snapshot.runs.map{it.runId},emptyList())}
        override suspend fun events(sessionId:UUID,batch:WireEventBatch):WireEventReceipt{calls+="events";batches+=batch;fail();return WireEventReceipt(batch.events.map{it.eventId},emptyList(),emptyList())}
        override fun close(){closeCount++}
    }
}

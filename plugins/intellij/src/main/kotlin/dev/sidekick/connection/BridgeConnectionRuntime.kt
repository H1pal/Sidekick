package dev.sidekick.connection

import dev.sidekick.contract.*
import dev.sidekick.transport.*
import kotlinx.coroutines.*
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import java.nio.file.Path
import java.util.UUID
import java.util.concurrent.atomic.AtomicLong

/** Owns a child lifetime only. The injected SDK scope always remains owned by the platform. */
class BridgeConnectionRuntime(owner: CoroutineScope, private val handle: UUID, discovery: Path,
    private val tokenStore: BridgeTokenStore, pluginVersion: String, ideBuild: String) : AutoCloseable {
    private val job = SupervisorJob(owner.coroutineContext[Job])
    private val scope = CoroutineScope(owner.coroutineContext + job + Dispatchers.IO)
    private val credentialWrites = Mutex()
    private val credentialRevision = AtomicLong()
    private val coordinator = BridgeCoordinator(CoordinatorPeerFactory {
        val endpoint = BridgeDiscoveryReader.read(discovery)
        val token = tokenStore.load(handle) ?: throw BridgeClientException(BridgeFailure.CREDENTIALS_UNAVAILABLE)
        ClientPeer(BridgeClient(endpoint, token, scope))
    }, BridgeRegistration(UUID.randomUUID(), RunWireMapper.name(pluginVersion), RunWireMapper.name(ideBuild),
        capabilities = listOf(BridgeCapability.JUNIT_STATUS)))
    init { scope.launch { coordinator.run() } }

    fun setProject(id: UUID, name: String, enabled: Boolean, initial: List<RunObservation> = emptyList()): Boolean =
        coordinator.setProject(id, name, enabled, initial)
    fun observe(run: RunObservation) = coordinator.observe(run)
    fun status(): ConnectionStatus = coordinator.status()
    fun replaceToken(token: BridgeToken): Job = updateCredentials { tokenStore.save(handle, token) }
    fun deleteToken(): Job = updateCredentials { tokenStore.delete(handle) }
    private fun updateCredentials(write: suspend () -> Unit): Job {
        val revision = credentialRevision.incrementAndGet()
        // Stop old requests immediately, before an IO dispatcher can start a credential write.
        coordinator.pauseForCredentials()
        return scope.launch {
            credentialWrites.withLock {
                if (revision != credentialRevision.get()) return@withLock
                try {
                    write()
                    if (revision == credentialRevision.get()) coordinator.credentialsChanged()
                } catch (error: com.intellij.openapi.progress.ProcessCanceledException) { throw error }
                catch (error: CancellationException) { throw error }
                catch (error: Exception) {
                    if (error is com.intellij.openapi.diagnostic.ControlFlowException) throw error
                    if (revision == credentialRevision.get()) coordinator.credentialsUnavailable()
                }
            }
        }
    }
    override fun close() { coordinator.close(); job.cancel() }

    private class ClientPeer(private val client: BridgeClient) : CoordinatorPeer {
        override suspend fun health() = client.health()
        override suspend fun register(request: BridgeRegistration, key: String) = client.register(request, key)
        override suspend fun heartbeat(sessionId: UUID) = client.heartbeat(sessionId)
        override suspend fun snapshot(sessionId: UUID, snapshot: WireSnapshot) = client.snapshot(sessionId, snapshot)
        override suspend fun events(sessionId: UUID, batch: WireEventBatch) = client.events(sessionId, batch)
        override fun close() = client.close()
    }
}

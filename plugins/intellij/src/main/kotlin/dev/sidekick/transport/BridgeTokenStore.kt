package dev.sidekick.transport

import com.intellij.credentialStore.CredentialAttributes
import com.intellij.credentialStore.Credentials
import com.intellij.credentialStore.generateServiceName
import com.intellij.ide.passwordSafe.PasswordSafe
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.awt.EventQueue
import java.util.UUID

/** Injectable blocking boundary. Implementations must never log or persist secrets elsewhere. */
interface BridgeCredentialBackend {
    fun load(handle: UUID): String?
    fun store(handle: UUID, secret: String?)
}

class PasswordSafeCredentialBackend(private val passwordSafe: () -> PasswordSafe = { PasswordSafe.instance }) : BridgeCredentialBackend {
    internal fun attributes(handle: UUID) = CredentialAttributes(generateServiceName("Sidekick", "Bridge Token $handle"))
    override fun load(handle: UUID): String? {
        offEdt()
        return passwordSafe().getPassword(attributes(handle))
    }
    override fun store(handle: UUID, secret: String?) {
        offEdt()
        passwordSafe()[attributes(handle)] = secret?.let { Credentials(null, it) }
    }
    private fun offEdt() {
        if (EventQueue.isDispatchThread()) BridgeJson.fail(BridgeFailure.CREDENTIALS_UNAVAILABLE)
    }
}

/** Explicit service wrapper; no application credential lookup occurs until a method is invoked. */
class BridgeTokenStore(private val backend: BridgeCredentialBackend = PasswordSafeCredentialBackend()) {
    suspend fun load(handle: UUID): BridgeToken? = io { backend.load(handle)?.let(BridgeToken::parse) }
    suspend fun save(handle: UUID, token: BridgeToken) { io { backend.store(handle, token.value()) } }
    suspend fun delete(handle: UUID) { io { backend.store(handle, null) } }

    private suspend fun <T> io(action: () -> T): T = withContext(Dispatchers.IO) {
        try { action() }
        catch (error: CancellationException) { throw error }
        catch (error: com.intellij.openapi.progress.ProcessCanceledException) { throw error }
        catch (error: BridgeClientException) { throw error }
        catch (error: Exception) {
            if (error is com.intellij.openapi.diagnostic.ControlFlowException) throw error
            BridgeJson.fail(BridgeFailure.CREDENTIALS_UNAVAILABLE)
        }
    }
}

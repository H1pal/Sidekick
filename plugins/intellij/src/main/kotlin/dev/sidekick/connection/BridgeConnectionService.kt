package dev.sidekick.connection

import com.intellij.ide.plugins.cl.PluginAwareClassLoader
import com.intellij.openapi.Disposable
import com.intellij.openapi.application.ApplicationInfo
import com.intellij.openapi.application.ApplicationManager
import com.intellij.openapi.components.Service
import dev.sidekick.transport.*
import kotlinx.coroutines.CoroutineScope
import java.nio.file.Path
import java.util.UUID

/** One application session. No credentials or endpoint is read until a project explicitly opts in. */
@Service(Service.Level.APP)
class BridgeConnectionService(scope: CoroutineScope) : Disposable {
    private val runtime = BridgeConnectionRuntime(scope,
        ApplicationManager.getApplication().getService(ConnectionMetadata::class.java).handle(),
        Path.of(System.getProperty("user.home"), "Library", "Application Support", "Sidekick", "bridge.json"),
        BridgeTokenStore(), (javaClass.classLoader as? PluginAwareClassLoader)?.pluginDescriptor?.version ?: "0.1.0-dev",
        ApplicationInfo.getInstance().build.asString())
    fun setProject(id: UUID, name: String, enabled: Boolean, initial: List<RunObservation> = emptyList()) =
        runtime.setProject(id, name, enabled, initial)
    fun observe(run: RunObservation) = runtime.observe(run)
    fun status() = runtime.status()
    fun replaceToken(token: BridgeToken) { runtime.replaceToken(token) }
    fun deleteToken() { runtime.deleteToken() }
    override fun dispose() = runtime.close()
}

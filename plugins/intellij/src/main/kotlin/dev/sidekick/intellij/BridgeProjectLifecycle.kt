package dev.sidekick.intellij

import com.intellij.openapi.Disposable
import com.intellij.openapi.application.ApplicationManager
import com.intellij.openapi.components.Service
import com.intellij.openapi.project.Project
import com.intellij.openapi.startup.ProjectActivity
import dev.sidekick.connection.*

@Service(Service.Level.PROJECT)
class BridgeProjectLifecycle(private val project: Project) : Disposable {
    private val projectId = project.getService(ProjectIdentity::class.java).id()
    private val gate = Any()
    @Volatile private var disposed = false
    @Volatile private var connection: BridgeConnectionService? = null

    /** Must be called on EDT; capture all observer data before crossing the async boundary. */
    fun enable(): Boolean {
        if (disposed || project.isDisposed) return false
        ApplicationManager.getApplication().assertIsDispatchThread()
        val app = ApplicationManager.getApplication().getService(BridgeConnectionService::class.java)
        val initial = project.getService(JUnitObserver::class.java).snapshot().mapNotNull { it.metadata() }
        val name = project.name
        // The gate commits pure coordinator state only; SDK calls and snapshot capture are above it.
        return synchronized(gate) {
            if (disposed || !app.setProject(projectId, name, true, initial)) false
            else { connection = app; true }
        }
    }
    fun publish(run: ObservedRun) {
        if (disposed || project.isDisposed) return
        if (!project.getService(ProjectConnectionSettings::class.java).enabled) return
        if (connection == null && !enable()) return
        run.metadata()?.let { connection?.observe(it) }
    }
    fun disable() = disconnect(false)
    override fun dispose() = disconnect(true)
    private fun disconnect(disposing: Boolean) {
        val previous = synchronized(gate) {
            if (disposing) disposed = true
            connection.also { connection = null }
        }
        previous?.setProject(projectId, "", false)
    }
}

class BridgeProjectStartup : ProjectActivity {
    override suspend fun execute(project: Project) {
        if (!project.getService(ProjectConnectionSettings::class.java).enabled) return
        ApplicationManager.getApplication().invokeLater {
            if (!project.isDisposed && project.getService(ProjectConnectionSettings::class.java).enabled)
                project.getService(BridgeProjectLifecycle::class.java).enable()
        }
    }
}

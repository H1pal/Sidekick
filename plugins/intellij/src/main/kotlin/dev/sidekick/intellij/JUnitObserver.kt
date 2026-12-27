package dev.sidekick.intellij

import com.intellij.execution.DefaultExecutionTarget
import com.intellij.execution.ExecutionListener
import com.intellij.execution.Executor
import com.intellij.execution.junit.JUnitConfiguration
import com.intellij.execution.process.ProcessHandler
import com.intellij.execution.runners.ExecutionEnvironment
import com.intellij.execution.testframework.sm.runner.SMTRunnerEventsAdapter
import com.intellij.execution.testframework.sm.runner.SMTestProxy.SMRootTestProxy
import com.intellij.execution.testframework.sm.runner.ui.SMTRunnerConsoleView
import com.intellij.execution.ui.RunContentDescriptor
import com.intellij.execution.ui.RunContentManager
import com.intellij.openapi.Disposable
import com.intellij.openapi.application.ApplicationManager
import com.intellij.openapi.components.*
import com.intellij.openapi.diagnostic.Logger
import com.intellij.openapi.project.Project
import com.intellij.util.Alarm
import dev.sidekick.core.*
import dev.sidekick.connection.*
import java.time.Instant
import java.util.IdentityHashMap
import java.util.UUID

@State(name = "SidekickProjectIdentity", storages = [Storage(StoragePathMacros.WORKSPACE_FILE)])
@Service(Service.Level.PROJECT)
class ProjectIdentity : PersistentStateComponent<ProjectIdentity.IdentityState> {
    class IdentityState { var id: String = UUID.randomUUID().toString() }
    private var identity = IdentityState()
    override fun getState() = identity
    override fun loadState(state: IdentityState) { identity = state }
    @Synchronized
    fun id(): UUID {
        val stored = identity.id
        val parsed = runCatching { UUID.fromString(stored) }.getOrNull()
        if (parsed != null && parsed.toString().equals(stored, ignoreCase = true)) return parsed
        return UUID.randomUUID().also { identity.id = it.toString() }
    }
}

data class ObservedRun(val key: RunKey, val state: RunState, val summary: TestSummary?, val reason: RunReason? = null,
    val displayName: String = "JUnit", val startedAt: String? = null, val finishedAt: String? = null) {
    fun metadata(): RunObservation? = startedAt?.let {
        RunObservation(key, displayName, it, finishedAt, state, summary, reason)
    }
    override fun toString(): String = "${state.name.lowercase()} · $displayName · ${key.runId} · tests=${summary?.started ?: "?"}"
}

/** Owns only metadata and exact in-memory result handles. No network or console capture. */
@Service(Service.Level.PROJECT)
class JUnitObserver(private val project: Project) : Disposable {
    private data class Target(val executor: Executor, val descriptor: RunContentDescriptor?, val handler: ProcessHandler, val executionId: Long)
    private data class Tracked(val key: RunKey, val environment: ExecutionEnvironment, var root: SMRootTestProxy?, var exitCode: Int? = null, var finished: Boolean = false, val displayName: String, val startedAt: String)
    private val targets = RunRegistry<Target>(project.getService(ProjectIdentity::class.java).id())
    private val active = IdentityHashMap<ProcessHandler, Tracked>()
    private val history = ObservedRunHistory()
    private val alarm = Alarm(Alarm.ThreadToUse.SWING_THREAD, this)
    private val log = Logger.getInstance(JUnitObserver::class.java)

    private fun onEdt(action: () -> Unit) {
        val app = ApplicationManager.getApplication()
        if (app.isDispatchThread) { if (!project.isDisposed) action() }
        else app.invokeLater { if (!project.isDisposed) action() }
    }

    fun started(environment: ExecutionEnvironment, handler: ProcessHandler) = onEdt {
        if (active.containsKey(handler)) return@onEdt
        val descriptor = RunContentManager.getInstance(project).findContentDescriptor(environment.executor, handler)
        // A reused tab must never become the target for an older run.
        val key = targets.register(Target(environment.executor, descriptor, handler, environment.executionId))
        val root = (descriptor?.executionConsole as? SMTRunnerConsoleView)?.resultsViewer?.testsRootNode
        val startedAt = Instant.now().toString()
        val displayName = RunWireMapper.name(environment.runProfile.name)
        active[handler] = Tracked(key, environment, root, displayName = displayName, startedAt = startedAt)
        publish(ObservedRun(key, RunState.RUNNING, null, displayName = displayName, startedAt = startedAt))
        if (handler.isProcessTerminated) terminated(handler, handler.exitCode ?: -1)
    }

    fun testingFinished(root: SMRootTestProxy) = onEdt {
        val entry = active.entries.firstOrNull { (handler, track) ->
            root.handler === handler || track.root === root ||
                (root.executionId != 0L && root.executionId == track.environment.executionId)
        } ?: return@onEdt
        entry.value.root = root
        entry.value.finished = true
        if (entry.value.exitCode != null) finish(entry.key)
    }

    fun terminated(handler: ProcessHandler, exitCode: Int) = onEdt {
        val track = active[handler] ?: return@onEdt
        track.exitCode = exitCode
        if (track.finished || handler.getUserData(ProcessHandler.TERMINATION_REQUESTED) == true) finish(handler)
        else alarm.addRequest({ if (!project.isDisposed) finish(handler) }, 1000)
    }

    private fun finish(handler: ProcessHandler) {
        val track = active.remove(handler) ?: return
        val root = track.root
        val summary = root?.let { summarizeJUnit(it, track.finished) }
        val evidence = RunEvidence(track.exitCode, handler.getUserData(ProcessHandler.TERMINATION_REQUESTED) == true, summary)
        targets.complete(track.key)
        publish(ObservedRun(track.key, evidence.state(), summary, evidence.reason(), track.displayName,
            track.startedAt, Instant.now().toString()))
    }

    private fun publish(run: ObservedRun) {
        history.publish(run)
        if (project.getService(ProjectConnectionSettings::class.java).enabled)
            project.getService(BridgeProjectLifecycle::class.java).publish(run)
        log.info("Sidekick observation project=${run.key.projectId} session=${run.key.sessionId} run=${run.key.runId} state=${run.state} reason=${run.reason} tests=${run.summary?.started}")
    }

    fun snapshot(): List<ObservedRun> {
        ApplicationManager.getApplication().assertIsDispatchThread()
        return history.snapshot()
    }

    /** Called only by explicit user action. Failure never opens another tab. */
    fun openResult(key: RunKey): Boolean {
        ApplicationManager.getApplication().assertIsDispatchThread()
        if (project.isDisposed) return false
        val target = targets.resolve(key) ?: return false
        val manager = RunContentManager.getInstance(project)
        val descriptor = target.descriptor ?: manager.findContentDescriptor(target.executor, target.handler) ?: return false
        if (descriptor.processHandler !== target.handler ||
            descriptor.executionId != target.executionId || manager.allDescriptors.none { it === descriptor }) return false
        manager.toFrontRunContent(target.executor, descriptor)
        return true
    }

    override fun dispose() { alarm.cancelAllRequests(); active.clear(); history.clear(); targets.clear() }
}

class JUnitExecutionListener : ExecutionListener {
    override fun processStarted(executorId: String, env: ExecutionEnvironment, handler: ProcessHandler) {
        val configuration = env.runProfile as? JUnitConfiguration ?: return
        if (env.executionTarget != DefaultExecutionTarget.INSTANCE || !configuration.defaultTargetName.isNullOrEmpty()) return
        env.project.getService(JUnitObserver::class.java).started(env, handler)
    }
    override fun processTerminated(executorId: String, env: ExecutionEnvironment, handler: ProcessHandler, exitCode: Int) {
        if (env.runProfile !is JUnitConfiguration) return
        env.project.getService(JUnitObserver::class.java).terminated(handler, exitCode)
    }
}

class JUnitTestListener(private val project: Project) : SMTRunnerEventsAdapter() {
    override fun onTestingFinished(root: SMRootTestProxy) {
        project.getService(JUnitObserver::class.java).testingFinished(root)
    }
}

internal fun summarizeJUnit(root: SMRootTestProxy, testingFinished: Boolean): TestSummary {
    val leaves = root.allTests.filter { !it.isSuite && !it.isConfig }
    return TestSummary(
        leaves.count { it.wasLaunched() || it.isIgnored },
        leaves.count { it.isPassed },
        leaves.count { it.isDefect && !it.isIgnored && !it.isInterrupted },
        leaves.count { it.isIgnored },
        // SDK cleanup also emits testingFinished. Empty discovery cannot prove that tests finished.
        testingFinished && leaves.isNotEmpty() && !root.isInterrupted && leaves.all { it.isFinal }
    )
}

/** In-memory metadata exposed by the observer snapshot. */
internal class ObservedRunHistory {
    private val active = LinkedHashMap<RunKey, ObservedRun>()
    private val completed = LinkedHashMap<RunKey, ObservedRun>()
    fun publish(run: ObservedRun) {
        if (run.state == RunState.RUNNING) {
            active[run.key] = run
        } else {
            active.remove(run.key)
            completed[run.key] = run
            while (completed.size > 50) completed.remove(completed.keys.first())
        }
    }
    fun snapshot(): List<ObservedRun> = active.values.toList() + completed.values.toList()
    fun clear() { active.clear(); completed.clear() }
}

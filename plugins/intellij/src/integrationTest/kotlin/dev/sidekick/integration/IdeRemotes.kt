package dev.sidekick.integration

import com.intellij.driver.client.Remote
import com.intellij.driver.sdk.Project

@Remote("dev.sidekick.intellij.JUnitObserver", plugin = "dev.sidekick.ide")
internal interface ObserverRemote {
    fun snapshot(): List<ObservedRemote>
    fun openResult(key: KeyRemote): Boolean
}
@Remote("dev.sidekick.intellij.ObservedRun", plugin = "dev.sidekick.ide")
internal interface ObservedRemote {
    fun getKey(): KeyRemote
    fun getState(): StateRemote
    fun getReason(): ReasonRemote?
    fun getSummary(): SummaryRemote?
    fun getDisplayName(): String
}
@Remote("dev.sidekick.core.RunKey", plugin = "dev.sidekick.ide")
internal interface KeyRemote {
    fun getProjectId(): UuidRemote
    fun getSessionId(): UuidRemote
    fun getRunId(): UuidRemote
}
@Remote("java.util.UUID") internal interface UuidRemote { fun getMostSignificantBits(): Long; fun getLeastSignificantBits(): Long }
@Remote("dev.sidekick.core.RunState", plugin = "dev.sidekick.ide") internal interface StateRemote { fun name(): String }
@Remote("dev.sidekick.core.RunReason", plugin = "dev.sidekick.ide") internal interface ReasonRemote { fun name(): String }
@Remote("dev.sidekick.core.TestSummary", plugin = "dev.sidekick.ide")
internal interface SummaryRemote { fun getStarted(): Int; fun getPassed(): Int; fun getFailed(): Int; fun getIgnored(): Int; fun getComplete(): Boolean }
@Remote("com.intellij.execution.RunManager")
internal interface RunManagerRemote { fun findConfigurationByName(name: String): SettingsRemote? }
@Remote("com.intellij.execution.RunnerAndConfigurationSettings") internal interface SettingsRemote
@Remote("com.intellij.execution.Executor") internal interface ExecutorRemote
@Remote("com.intellij.execution.executors.DefaultRunExecutor")
internal interface RunExecutorRemote { fun getRunExecutorInstance(): ExecutorRemote }
@Remote("com.intellij.execution.ui.RunContentManager")
internal interface ContentManagerRemote {
    fun getSelectedContent(): DescriptorRemote?
    fun getAllDescriptors(): List<DescriptorRemote>
    fun removeRunContent(executor: ExecutorRemote, descriptor: DescriptorRemote): Boolean
}
@Remote("com.intellij.execution.ui.RunContentDescriptor")
internal interface DescriptorRemote {
    fun getExecutionId(): Long
    fun getProcessHandler(): HandlerRemote?
    fun getExecutionConsole(): ConsoleRemote?
    fun getAttachedContent(): ContentRemote?
}
@Remote("com.intellij.execution.process.ProcessHandler")
internal interface HandlerRemote { fun isProcessTerminated(): Boolean; fun destroyProcess(); fun getExitCode(): Int? }
@Remote("com.intellij.execution.impl.ExecutionManagerImpl")
internal interface ExecutionManagerRemote { fun stopProcess(handler: HandlerRemote) }
@Remote("com.intellij.ide.impl.ProjectUtil")
internal interface ProjectUtilRemote { fun openOrImport(path: String, projectToClose: Project?, forceNewFrame: Boolean): Project? }
@Remote("com.intellij.execution.runners.ExecutionEnvironmentBuilder")
internal interface EnvironmentBuilderRemote {
    fun create(executor: ExecutorRemote, settings: SettingsRemote): EnvironmentBuilderRemote
    fun contentToReuse(descriptor: DescriptorRemote): EnvironmentBuilderRemote
    fun build(): EnvironmentRemote
}

@Remote("com.intellij.execution.testframework.sm.runner.ui.SMTRunnerConsoleView", plugin = "dev.sidekick.ide")
internal interface ConsoleRemote { fun getResultsViewer(): ResultsRemote }
@Remote("com.intellij.execution.testframework.sm.runner.ui.SMTestRunnerResultsForm", plugin = "dev.sidekick.ide")
internal interface ResultsRemote { fun getTestsRootNode(): RootRemote; fun isRunning(): Boolean; fun getEndTime(): Long }
@Remote("com.intellij.execution.testframework.sm.runner.SMTestProxy\$SMRootTestProxy", plugin = "dev.sidekick.ide")
internal interface RootRemote {
    fun isInterrupted(): Boolean
    fun isInProgress(): Boolean
    fun isFinal(): Boolean
    fun isEmptySuite(): Boolean
    fun wasTerminated(): Boolean
    fun isTestsReporterAttached(): Boolean
    fun getMagnitude(): Int
    fun getExecutionId(): Long
    fun getEndTimeMillis(): Long?
}
@Remote("dev.sidekick.connection.ProjectConnectionSettings", plugin = "dev.sidekick.ide")
internal interface OptInRemote { fun getEnabled(): Boolean }

@Remote("com.intellij.openapi.roots.ProjectRootManager")
internal interface ProjectRootsRemote { fun getProjectSdk(): SdkRemote? }
@Remote("com.intellij.openapi.projectRoots.Sdk")
internal interface SdkRemote { fun getHomeDirectory(): SdkHomeRemote? }
@Remote("com.intellij.openapi.vfs.VirtualFile")
internal interface SdkHomeRemote { fun isValid(): Boolean }

@Remote("com.intellij.openapi.vfs.LocalFileSystem")
internal interface LocalFileSystemRemote {
    fun getInstance(): LocalFileSystemRemote
    fun refreshAndFindFileByPath(path: String): SdkHomeRemote?
}

@Remote("com.intellij.execution.runners.ExecutionEnvironment")
internal interface EnvironmentRemote {
    fun getProject(): Project
    fun getRunner(): RunnerRemote
    fun getExecutionId(): Long
    fun getContentToReuse(): DescriptorRemote?
}
@Remote("com.intellij.execution.runners.ProgramRunner")
internal interface RunnerRemote { fun execute(environment: EnvironmentRemote) }
@Remote("com.intellij.ui.content.Content") internal interface ContentRemote
@Remote("java.lang.Object") internal interface ObjectRemote
@Remote("java.util.IdentityHashMap")
internal interface IdentityMapRemote {
    fun clear()
    fun put(key: Any?, value: Int): Int?
    fun containsKey(key: Any?): Boolean
}

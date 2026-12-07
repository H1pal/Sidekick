package dev.sidekick.integration

import com.intellij.driver.client.Driver
import com.intellij.driver.model.OnDispatcher
import com.intellij.driver.model.LockSemantics
import com.intellij.driver.sdk.Project
import com.intellij.driver.sdk.getOpenProjects
import com.intellij.driver.sdk.waitForIndicators
import com.intellij.driver.sdk.waitFor
import com.intellij.ide.starter.driver.engine.runIdeWithDriver
import com.intellij.ide.starter.models.TestCase
import com.intellij.ide.starter.project.LocalProjectInfo
import com.intellij.tools.ide.performanceTesting.commands.SdkObject
import org.junit.jupiter.api.Assertions.*
import org.junit.jupiter.api.Test
import java.nio.file.Files
import java.util.UUID
import kotlin.time.Duration.Companion.minutes

class JUnitJourneyIntegrationTest {
    private data class Run(val key: KeyRemote, val projectId: String, val runId: String, val state: String,
        val reason: String?, val name: String, val started: Int?, val passed: Int?, val failed: Int?, val ignored: Int?, val complete: Boolean?)
    private val evidence = mutableListOf<String>()
    private fun Driver.edt(code: Driver.() -> Unit) = withContext(OnDispatcher.EDT, code = code)
    private fun UuidRemote.id() = UUID(getMostSignificantBits(), getLeastSignificantBits()).toString()
    private fun Driver.runs(project: Project): List<Run> = withContext(OnDispatcher.EDT) {
        service(ObserverRemote::class, project).snapshot().map {
            val k = it.getKey(); val s = it.getSummary()
            Run(k, k.getProjectId().id(), k.getRunId().id(), it.getState().name(), it.getReason()?.name(),
                it.getDisplayName(), s?.getStarted(), s?.getPassed(), s?.getFailed(), s?.getIgnored(), s?.getComplete())
        }
    }
    private fun Driver.executor() = utility(RunExecutorRemote::class).getRunExecutorInstance()
    private fun Driver.contents(p: Project) = service(ContentManagerRemote::class, p)
    private fun Driver.launch(p: Project, name: String, reuse: DescriptorRemote? = null): Run {
        val before = runs(p).map { it.runId }.toSet()
        waitFor("Native JUnit configuration $name is loaded", timeout = 2.minutes) {
            withContext(OnDispatcher.EDT) { service(RunManagerRemote::class, p).findConfigurationByName(name) != null }
        }
        val sdkWasValid = withContext(OnDispatcher.EDT) {
            service(ProjectRootsRemote::class, p).getProjectSdk()?.getHomeDirectory()?.isValid() == true
        }
        // Native project SDK lookup uses findFileByPath only; refresh the owned fixture outside EDT/read locks.
        val refreshed = withContext(OnDispatcher.DEFAULT, LockSemantics.NO_LOCK) {
            utility(LocalFileSystemRemote::class).getInstance()
                .refreshAndFindFileByPath(OwnedSample.sdkHome.toString())?.isValid() == true
        }
        edt {
            val sdk = checkNotNull(service(ProjectRootsRemote::class, p).getProjectSdk())
            val sdkValid = sdk.getHomeDirectory()?.isValid() == true
            evidence += "sdk\t$name\tbefore=$sdkWasValid\trefresh=$refreshed\tafter=$sdkValid\thome=${sdk.getHomePath()}"
            check(refreshed && sdkValid) { "Owned project SDK remains invalid after refresh before $name" }
            val settings = checkNotNull(service(RunManagerRemote::class, p).findConfigurationByName(name)) { "Missing native JUnit config: $name" }
            if (reuse == null) utility(ProgramRunnerRemote::class).executeConfiguration(p, settings, executor())
            else utility(EnvironmentBuilderRemote::class).create(executor(), settings).contentToReuse(reuse).buildAndExecute()
        }
        var observed: Run? = null
        waitFor("JUnit observer receives $name", timeout = 2.minutes) {
            observed = runs(p).singleOrNull { it.runId !in before && it.name == name }
            observed != null
        }
        return checkNotNull(observed)
    }
    private fun Driver.terminal(p: Project, run: Run): Run {
        var result: Run? = null
        waitFor("JUnit terminates ${run.name}", timeout = 2.minutes) {
            result = runs(p).singleOrNull { it.runId == run.runId && it.state != "RUNNING" }
            result != null
        }
        val r = checkNotNull(result)
        evidence += "${r.name}\t${r.projectId}\t${r.runId}\t${r.state}\t${r.reason}\t${r.started}\t${r.passed}\t${r.failed}\t${r.ignored}\t${r.complete}"
        edt {
            val d = descriptor(p, r)
            val view = checkNotNull(d.getExecutionConsole()).getResultsViewer()
            val root = view.getTestsRootNode()
            evidence += "native\t${r.name}\texecution=${d.getExecutionId()}\texit=${d.getProcessHandler()?.getExitCode()}\trootExecution=${root.getExecutionId()}\tmagnitude=${root.getMagnitude()}\tinterrupted=${root.isInterrupted()}\tinProgress=${root.isInProgress()}\tfinal=${root.isFinal()}\tempty=${root.isEmptySuite()}\tterminated=${root.wasTerminated()}\treporter=${root.isTestsReporterAttached()}\trootEnd=${root.getEndTimeMillis()}\tviewRunning=${view.isRunning()}\tviewEnd=${view.getEndTime()}"
        }
        return r
    }
    private fun Driver.descriptor(p: Project, run: Run): DescriptorRemote = withContext(OnDispatcher.EDT) {
        checkNotNull(contents(p).getAllDescriptors().lastOrNull { it.getRunConfigurationName() == run.name })
    }
    private fun Driver.stop(p: Project, run: Run) = edt {
        utility(ExecutionManagerRemote::class).stopProcess(checkNotNull(descriptor(p, run).getProcessHandler()))
    }
    private fun Driver.exact(p: Project, run: Run) {
        val expected = withContext(OnDispatcher.EDT) { descriptor(p, run).getExecutionId() }
        edt { assertTrue(service(ObserverRemote::class, p).openResult(run.key), "Exact result is available") }
        waitFor("Exact native result selected for ${run.name}", timeout = 2.minutes) {
            withContext(OnDispatcher.EDT) { contents(p).getSelectedContent()?.getExecutionId() == expected }
        }
    }
    @Test fun nativeJunitLifecycleConcurrentProjectsAndExactResults() {
        val tag = UUID.randomUUID().toString().take(8)
        val a = OwnedSample.prepare("sidekick-e2e-a-$tag")
        val b = OwnedSample.prepare("sidekick-e2e-b-$tag")
        val sdk = SdkObject(OwnedSample.sdkName, "JavaSDK", OwnedSample.sdkHome)
        val context = OwnedStarter.context("sidekick-junit-$tag", TestCase(OwnedStarter.ide(), LocalProjectInfo(a), sdk = sdk))
        context.addProjectToTrustedLocations(b)
        try {
            context.runIdeWithDriver().useDriverAndCloseIde {
                waitFor("First copied project opens", timeout = 2.minutes) { getOpenProjects().any { it.getName() == a.fileName.toString() } }
                val pa = getOpenProjects().single { it.getName() == a.fileName.toString() }
                waitForIndicators(pa, 2.minutes)
                assertFalse(service(OptInRemote::class, pa).getEnabled(), "A fresh project must not opt in")
                val pass = terminal(pa, launch(pa, "PassScenario"))
                val fail = terminal(pa, launch(pa, "FailScenario"))
                val cancel = launch(pa, "CancelScenario"); assertEquals("RUNNING", cancel.state)
                stop(pa, cancel); val cancelled = terminal(pa, cancel)
                val zero = terminal(pa, launch(pa, "ZeroScenario"))
                val ignored = terminal(pa, launch(pa, "IgnoredScenario"))
                val missing = terminal(pa, launch(pa, "MissingResultScenario"))
                val early = terminal(pa, launch(pa, "EarlyProtocolExit"))
                utility(ProjectUtilRemote::class).openOrImport(b.toString(), null, true)
                waitFor("Second copied project opens", timeout = 2.minutes) { getOpenProjects().any { it.getName() == b.fileName.toString() } }
                val pb = getOpenProjects().single { it.getName() == b.fileName.toString() }
                waitForIndicators(pb, 2.minutes)
                assertFalse(service(OptInRemote::class, pb).getEnabled(), "A second fresh project must not opt in")
                val concurrent = listOf(pa, pb).flatMap { p -> listOf("ConcurrentOne", "ConcurrentTwo", "ConcurrentThree").map { p to launch(p, it) } }
                assertEquals(6, concurrent.map { it.second.runId }.toSet().size)
                assertEquals(2, concurrent.map { it.second.projectId }.toSet().size)
                listOf(pa, pb).forEach { p -> assertEquals(3, runs(p).count { it.state == "RUNNING" }) }
                concurrent.forEach { (p, r) -> stop(p, r) }
                concurrent.forEach { (p, r) -> assertEquals("CANCELLED", terminal(p, r).state) }
                exact(pa, pass); exact(pa, fail); exact(pb, concurrent.last().second)
                // Close a specific result, then verify the old key cannot select a different result.
                val closed = concurrent.first { it.first == pa }.second
                val closeDescriptor = descriptor(pa, closed)
                edt { assertTrue(contents(pa).removeRunContent(executor(), closeDescriptor)) }
                exact(pa, fail)
                edt {
                    val selected = contents(pa).getSelectedContent()?.getExecutionId()
                    assertFalse(service(ObserverRemote::class, pa).openResult(closed.key))
                    assertEquals(selected, contents(pa).getSelectedContent()?.getExecutionId())
                }
                val old = concurrent.first { it.first == pa && it.second.runId != closed.runId }.second
                val reused = terminal(pa, launch(pa, "PassScenario", descriptor(pa, old)))
                assertNotEquals(old.runId, reused.runId); exact(pa, reused)
                edt {
                    val selected = contents(pa).getSelectedContent()?.getExecutionId()
                    assertFalse(service(ObserverRemote::class, pa).openResult(old.key))
                    assertEquals(selected, contents(pa).getSelectedContent()?.getExecutionId())
                }
                evidence += "exact-result-and-closed-reused-tab\tPASS"
                assertAll("six native JUnit scenario expectations",
                    { assertEquals("PASSED", pass.state); assertEquals(1, pass.passed) },
                    { assertEquals("FAILED", fail.state); assertEquals("TEST_FAILURE", fail.reason) },
                    { assertEquals("CANCELLED", cancelled.state); assertEquals("USER_CANCEL", cancelled.reason) },
                    { assertEquals("NO_TESTS", zero.state); assertEquals("NO_TESTS", zero.reason) },
                    { assertEquals("NO_TESTS", ignored.state); assertEquals(1, ignored.ignored) },
                    { assertEquals("UNKNOWN", missing.state); assertEquals("INCOMPLETE_RESULTS", missing.reason) },
                    { assertEquals("UNKNOWN", early.state); assertEquals("INCOMPLETE_RESULTS", early.reason) })
            }
            OwnedStarter.assertNoIdeErrors()
        } finally {
            Files.write(OwnedStarter.root.resolve("junit-journey-$tag.tsv"), evidence)
        }
    }
}

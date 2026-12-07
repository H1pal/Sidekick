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
    private data class Run(val key: KeyRemote, val projectId: String, val sessionId: String, val runId: String, val state: String,
        val reason: String?, val name: String, val started: Int?, val passed: Int?, val failed: Int?, val ignored: Int?, val complete: Boolean?, val identity: LaunchIdentity? = null)
    private data class LaunchIdentity(val environment: EnvironmentRemote, val executionId: Long,
        val descriptor: DescriptorRemote, val handler: HandlerRemote, val content: ContentRemote)
    private data class Outcome(val state: String, val reason: String?, val passed: Int?, val ignored: Int?, val exitCode: Int?)
    private lateinit var identities: IdentityMapRemote
    private fun same(a: Any?, b: Any?): Boolean {
        if (a == null || b == null) return false
        identities.clear()
        identities.put(a, 1)
        return identities.containsKey(b)
    }
    private fun Driver.checkIdentityTransport() {
        identities = new(IdentityMapRemote::class)
        val first = new(ObjectRemote::class)
        val second = new(ObjectRemote::class)
        assertTrue(same(first, first))
        assertFalse(same(first, second))
        assertFalse(same(first, null)); assertFalse(same(null, first)); assertFalse(same(null, null))
        evidence += "identity-transport\tPASS"
    }
    private val evidence = mutableListOf<String>()
    private fun Driver.edt(code: Driver.() -> Unit) = withContext(OnDispatcher.EDT, code = code)
    private fun UuidRemote.id() = UUID(getMostSignificantBits(), getLeastSignificantBits()).toString()
    private fun Driver.runs(project: Project): List<Run> = withContext(OnDispatcher.EDT) {
        service(ObserverRemote::class, project).snapshot().map {
            val k = it.getKey(); val s = it.getSummary()
            Run(k, k.getProjectId().id(), k.getSessionId().id(), k.getRunId().id(), it.getState().name(), it.getReason()?.name(),
                it.getDisplayName(), s?.getStarted(), s?.getPassed(), s?.getFailed(), s?.getIgnored(), s?.getComplete())
        }
    }
    private fun Driver.executor() = utility(RunExecutorRemote::class).getRunExecutorInstance()
    private fun Driver.contents(p: Project) = service(ContentManagerRemote::class, p)
    private fun Driver.launch(p: Project, name: String, reuse: DescriptorRemote? = null): Run {
        val before = runs(p).map { Triple(it.projectId, it.sessionId, it.runId) }.toSet()
        val oldHandlers = withContext(OnDispatcher.EDT) { contents(p).getAllDescriptors().mapNotNull { it.getProcessHandler() } }
        var environment: EnvironmentRemote? = null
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
            evidence += "sdk\t$name\tbefore=$sdkWasValid\trefresh=$refreshed\tafter=$sdkValid"
            check(refreshed && sdkValid) { "Owned project SDK remains invalid after refresh before $name" }
            val settings = checkNotNull(service(RunManagerRemote::class, p).findConfigurationByName(name)) { "Missing native JUnit config: $name" }
            val builder = utility(EnvironmentBuilderRemote::class).create(executor(), settings)
            if (reuse != null) builder.contentToReuse(reuse)
            environment = builder.build()
            checkNotNull(environment).getRunner().execute(checkNotNull(environment))
        }
        val env = checkNotNull(environment)
        var observed: Run? = null
        waitFor("Fresh native identity for $name", timeout = 2.minutes) {
            withContext(OnDispatcher.EDT) {
                val fresh = runs(p).filter { Triple(it.projectId, it.sessionId, it.runId) !in before }
                check(fresh.size <= 1) { "Ambiguous owned launch: ${fresh.size} new keys" }
                val run = fresh.singleOrNull() ?: return@withContext false
                assertTrue(same(p, env.getProject()), "Executed environment belongs to the requested project")
                assertEquals(name, run.name, "Only the requested owned launch appears")
                val id = env.getExecutionId()
                val descriptor = env.getContentToReuse() ?: return@withContext false
                val handler = descriptor.getProcessHandler() ?: return@withContext false
                val content = descriptor.getAttachedContent() ?: return@withContext false
                if (id == 0L || descriptor.getExecutionId() != id || oldHandlers.any { same(it, handler) }) return@withContext false
                if (contents(p).getAllDescriptors().count { same(it, descriptor) } != 1) return@withContext false
                val root = descriptor.getExecutionConsole()?.getResultsViewer()?.getTestsRootNode() ?: return@withContext false
                if (root.getExecutionId() != id) return@withContext false
                if (!same(descriptor, env.getContentToReuse()) || !same(handler, descriptor.getProcessHandler()) || env.getExecutionId() != id) return@withContext false
                // Verify the new key resolves to this environment's actual result, not just a new snapshot row.
                if (!service(ObserverRemote::class, p).openResult(run.key)) return@withContext false
                val selected = contents(p).getSelectedContent() ?: return@withContext false
                if (!same(selected, descriptor) || !same(selected.getProcessHandler(), handler) || selected.getExecutionId() != id) return@withContext false
                assertTrue(same(descriptor, env.getContentToReuse()), "Refetched descriptor has server identity")
                assertTrue(same(handler, descriptor.getProcessHandler()), "Refetched handler has server identity")
                observed = run.copy(identity = LaunchIdentity(env, id, descriptor, handler, content))
                evidence += "launch-identity\t$name\t${run.projectId}\t${run.sessionId}\t${run.runId}\texecution=$id\tPASS"
                true
            }
        }
        return checkNotNull(observed)
    }
    private fun Driver.terminal(p: Project, run: Run): Run {
        var result: Run? = null
        waitFor("JUnit terminates ${run.name}", timeout = 2.minutes) {
            result = runs(p).singleOrNull { it.projectId == run.projectId && it.sessionId == run.sessionId && it.runId == run.runId && it.state != "RUNNING" }
            result != null
        }
        val r = checkNotNull(result).copy(identity = run.identity)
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
        val identity = checkNotNull(run.identity)
        val descriptor = contents(p).getAllDescriptors().single { same(it, identity.descriptor) }
        assertEquals(identity.executionId, descriptor.getExecutionId())
        assertTrue(same(identity.handler, descriptor.getProcessHandler()))
        descriptor
    }
    private fun Driver.stop(p: Project, run: Run) = edt {
        descriptor(p, run)
        utility(ExecutionManagerRemote::class).stopProcess(checkNotNull(run.identity).handler)
    }
    private fun Driver.exact(p: Project, run: Run) {
        edt { descriptor(p, run); assertTrue(service(ObserverRemote::class, p).openResult(run.key), "Exact result is available") }
        waitFor("Exact native result selected for ${run.name}", timeout = 2.minutes) {
            withContext(OnDispatcher.EDT) {
                val selected = contents(p).getSelectedContent()
                val identity = checkNotNull(run.identity)
                same(selected, identity.descriptor) && same(selected?.getProcessHandler(), identity.handler) && selected?.getExecutionId() == identity.executionId
            }
        }
        evidence += "exact\t${run.runId}\tPASS"
    }
    private fun Driver.staleKeepsSelection(p: Project, stale: Run, survivor: Run) {
        exact(p, survivor)
        edt {
            val before = checkNotNull(contents(p).getSelectedContent())
            val handler = checkNotNull(before.getProcessHandler())
            val id = before.getExecutionId()
            assertNotEquals(0L, id)
            assertFalse(service(ObserverRemote::class, p).openResult(stale.key))
            val after = checkNotNull(contents(p).getSelectedContent())
            assertTrue(same(before, after)); assertTrue(same(handler, after.getProcessHandler()))
            assertEquals(id, after.getExecutionId())
        }
    }
    @Test fun nativeJunitLifecycleConcurrentProjectsAndExactResults() {
        val tag = UUID.randomUUID().toString().take(8)
        val a = OwnedSample.prepare("sidekick-e2e-a-$tag")
        val b = OwnedSample.prepare("sidekick-e2e-b-$tag")
        val sdk = SdkObject(OwnedSample.sdkName, "JavaSDK", OwnedSample.sdkHome)
        val context = OwnedStarter.context("sidekick-junit-$tag", TestCase(OwnedStarter.ide(), LocalProjectInfo(a), sdk = sdk))
        context.addProjectToTrustedLocations(b)
        lateinit var outcomes: List<Outcome>
        try {
            context.runIdeWithDriver().useDriverAndCloseIde {
              withContext(OnDispatcher.DEFAULT, LockSemantics.NO_LOCK) {
                checkIdentityTransport()
                waitFor("First copied project opens", timeout = 2.minutes) { getOpenProjects().any { it.getName() == a.fileName.toString() } }
                val pa = getOpenProjects().single { it.getName() == a.fileName.toString() }
                waitForIndicators(pa, 2.minutes)
                assertFalse(service(OptInRemote::class, pa).getEnabled(), "A fresh project must not opt in")
                val pass = terminal(pa, launch(pa, "PassScenario")); exact(pa, pass)
                val fail = terminal(pa, launch(pa, "FailScenario")); exact(pa, fail)
                val cancel = launch(pa, "CancelScenario"); assertEquals("RUNNING", cancel.state)
                stop(pa, cancel); val cancelled = terminal(pa, cancel)
                val zero = terminal(pa, launch(pa, "ZeroScenario"))
                val ignored = terminal(pa, launch(pa, "IgnoredScenario"))
                val missing = terminal(pa, launch(pa, "MissingResultScenario"))
                val early = terminal(pa, launch(pa, "EarlyProtocolExit"))
                val processError = terminal(pa, launch(pa, "ProcessErrorScenario"))
                utility(ProjectUtilRemote::class).openOrImport(b.toString(), null, true)
                waitFor("Second copied project opens", timeout = 2.minutes) { getOpenProjects().any { it.getName() == b.fileName.toString() } }
                val pb = getOpenProjects().single { it.getName() == b.fileName.toString() }
                waitForIndicators(pb, 2.minutes)
                assertFalse(service(OptInRemote::class, pb).getEnabled(), "A second fresh project must not opt in")
                val concurrent = listOf(pa, pb).flatMap { p -> listOf("ConcurrentOne", "ConcurrentTwo", "ConcurrentThree").map { p to launch(p, it) } }
                assertEquals(6, concurrent.map { it.second.runId }.toSet().size)
                assertEquals(2, concurrent.map { it.second.projectId }.toSet().size)
                assertEquals(2, concurrent.map { it.second.sessionId }.toSet().size)
                listOf(pa, pb).forEach { p -> assertEquals(3, runs(p).count { it.state == "RUNNING" }) }
                assertEquals(6, concurrent.map { checkNotNull(it.second.identity).executionId }.toSet().size)
                listOf(pa, pb).forEach { p ->
                    val owned = concurrent.filter { same(it.first, p) }.map { it.second }
                    assertEquals(1, owned.map { it.sessionId }.toSet().size)
                    assertEquals(1, owned.map { it.projectId }.toSet().size)
                }
                evidence += "concurrent-project-session-ownership-mix0\tPASS"
                concurrent.forEach { (p, r) -> exact(p, r) }
                concurrent.forEach { (p, r) -> stop(p, r) }
                concurrent.forEach { (p, r) -> assertEquals("CANCELLED", terminal(p, r).state) }
                exact(pb, concurrent.last().second)
                // Close a specific result, then verify the old key cannot select a different result.
                val closed = concurrent.first { same(it.first, pa) }.second
                val closeDescriptor = descriptor(pa, closed)
                edt { assertTrue(contents(pa).removeRunContent(executor(), closeDescriptor)) }
                edt { assertTrue(contents(pa).getAllDescriptors().none { same(it, closeDescriptor) }, "Closed descriptor is absent") }
                val survivor = concurrent.last { same(it.first, pa) }.second
                staleKeepsSelection(pa, closed, survivor)
                val old = concurrent.first { same(it.first, pa) && it.second.runId != closed.runId }.second
                val oldIdentity = checkNotNull(old.identity)
                val reused = terminal(pa, launch(pa, "PassScenario", descriptor(pa, old)))
                val newIdentity = checkNotNull(reused.identity)
                assertNotEquals(old.runId, reused.runId)
                assertNotEquals(oldIdentity.executionId, newIdentity.executionId)
                assertTrue(same(oldIdentity.content, newIdentity.content), "Requested tab content was actually reused")
                assertFalse(same(oldIdentity.handler, newIdentity.handler), "Reused tab has a fresh handler")
                exact(pa, reused)
                staleKeepsSelection(pa, old, reused)
                evidence += "exact-result-and-closed-reused-tab\tPASS"
                outcomes = listOf(pass, fail, cancelled, zero, ignored, missing, early, processError).map {
                    Outcome(it.state, it.reason, it.passed, it.ignored, checkNotNull(it.identity).handler.getExitCode())
                }
              }
            }
            OwnedStarter.assertNoIdeErrors()
            evidence += "normal-shutdown-and-no-ide-errors\tPASS"
            val pass = outcomes[0]; val fail = outcomes[1]; val cancelled = outcomes[2]; val zero = outcomes[3]
            val ignored = outcomes[4]; val missing = outcomes[5]; val early = outcomes[6]; val processError = outcomes[7]
            assertAll("native JUnit scenario expectations",
                    { assertEquals("PASSED", pass.state); assertEquals(1, pass.passed) },
                    { assertEquals("FAILED", fail.state); assertEquals("TEST_FAILURE", fail.reason) },
                    { assertEquals("CANCELLED", cancelled.state); assertEquals("USER_CANCEL", cancelled.reason) },
                    { assertEquals("NO_TESTS", zero.state); assertEquals("NO_TESTS", zero.reason) },
                    { assertEquals("NO_TESTS", ignored.state); assertEquals(1, ignored.ignored) },
                    { assertEquals("UNKNOWN", missing.state); assertEquals("INCOMPLETE_RESULTS", missing.reason) },
                    { assertEquals("UNKNOWN", early.state); assertEquals("INCOMPLETE_RESULTS", early.reason) },
                    { assertEquals(17, processError.exitCode); assertEquals("FAILED", processError.state); assertEquals("PROCESS_ERROR", processError.reason) })
            evidence += "native-scenario-expectations\tPASS"
        } finally {
            Files.write(OwnedStarter.root.resolve("junit-journey-$tag.tsv"), evidence)
        }
    }
}

package dev.sidekick.intellij

import com.intellij.execution.testframework.sm.runner.SMTestProxy
import dev.sidekick.core.RunEvidence
import dev.sidekick.core.RunReason
import dev.sidekick.core.RunState
import org.junit.Assert.*
import org.junit.Test

class SMResultSummaryTest {
    private fun root(vararg leaves: SMTestProxy) = SMTestProxy.SMRootTestProxy().apply {
        setSuiteStarted()
        leaves.forEach(::addChild)
    }
    private fun passed() = SMTestProxy("passed", false, null).apply { setStarted(); setFinished() }
    private fun ignored() = SMTestProxy("ignored", false, null).apply { setStarted(); setTestIgnored("fixture", null) }
    private fun running() = SMTestProxy("running", false, null).apply { setStarted() }
    private fun failed(error: Boolean = false) = SMTestProxy("failed", false, null).apply {
        setStarted(); setTestFailed("fixture", null, error)
    }

    @Test fun `IDE ignored tests are excluded from passed and failed counts`() {
        val root = root(ignored()).apply { setFinished() }
        val summary = summarizeJUnit(root, true)
        assertEquals(1, summary.started)
        assertEquals(0, summary.passed)
        assertEquals(0, summary.failed)
        assertEquals(1, summary.ignored)
        assertTrue(summary.complete)
        assertEquals(RunState.NO_TESTS, RunEvidence(0, summary = summary).state())
        assertEquals(RunReason.NO_TESTS, RunEvidence(0, summary = summary).reason())
    }

    @Test fun `interrupted leaf is incomplete rather than an observed test failure`() {
        val root = root(running()).apply { setTerminated() }
        val summary = summarizeJUnit(root, true)
        assertEquals(1, summary.started)
        assertEquals(0, summary.failed)
        assertEquals(0, summary.ignored)
        assertFalse(summary.complete)
        assertEquals(RunState.UNKNOWN, RunEvidence(0, summary = summary).state())
        assertEquals(RunReason.INCOMPLETE_RESULTS, RunEvidence(0, summary = summary).reason())
    }

    @Test fun `SDK finish fallback without test protocol is not an empty completed result`() {
        val root = root().apply { setFinished() }
        val summary = summarizeJUnit(root, true)
        assertEquals(0, summary.started)
        assertFalse(summary.complete)
        assertEquals(RunState.UNKNOWN, RunEvidence(0, summary = summary).state())
    }

    @Test fun `reporter attachment and empty tree alone do not prove normal completion`() {
        val root = root().apply { setTestsReporterAttached(); setFinished() }
        val summary = summarizeJUnit(root, true)
        assertFalse(summary.complete)
        assertEquals(RunState.UNKNOWN, RunEvidence(0, summary = summary).state())
    }

    @Test fun `empty suite discovery interrupted by SDK stays incomplete`() {
        val suite = SMTestProxy("empty suite", true, null)
        val root = root(suite).apply { setTestsReporterAttached(); setTerminated() }
        val summary = summarizeJUnit(root, true)
        assertEquals(0, summary.started)
        assertEquals(0, summary.failed)
        assertFalse(summary.complete)
        assertEquals(RunState.UNKNOWN, RunEvidence(0, summary = summary).state())
    }

    @Test fun `genuine failed leaf survives another interrupted leaf`() {
        val root = root(failed(), running()).apply { setTerminated() }
        val summary = summarizeJUnit(root, true)
        assertEquals(2, summary.started)
        assertEquals(1, summary.failed)
        assertFalse(summary.complete)
        assertEquals(RunState.FAILED, RunEvidence(0, summary = summary).state())
        assertEquals(RunReason.TEST_FAILURE, RunEvidence(0, summary = summary).reason())
    }

    @Test fun `genuine error leaf survives another interrupted leaf`() {
        val root = root(failed(error = true), running()).apply { setTerminated() }
        val summary = summarizeJUnit(root, true)
        assertEquals(1, summary.failed)
        assertFalse(summary.complete)
        assertEquals(RunState.FAILED, RunEvidence(0, summary = summary).state())
        assertEquals(RunReason.TEST_FAILURE, RunEvidence(0, summary = summary).reason())
    }

    @Test fun `completed positive passed results still pass`() {
        val root = root(passed(), passed()).apply { setFinished() }
        val summary = summarizeJUnit(root, true)
        assertEquals(2, summary.started)
        assertEquals(2, summary.passed)
        assertEquals(0, summary.failed)
        assertTrue(summary.complete)
        assertEquals(RunState.PASSED, RunEvidence(0, summary = summary).state())
    }

    @Test fun `ignored and passed results never double count an ignored leaf`() {
        val root = root(passed(), ignored()).apply { setFinished() }
        val summary = summarizeJUnit(root, true)
        assertEquals(2, summary.started)
        assertEquals(1, summary.passed)
        assertEquals(1, summary.ignored)
        assertEquals(0, summary.failed)
        assertTrue(summary.complete)
        assertEquals(RunState.PASSED, RunEvidence(0, summary = summary).state())
    }

    @Test fun `explicit stop still wins over an observed failure`() {
        val root = root(failed(), running()).apply { setTerminated() }
        val summary = summarizeJUnit(root, true)
        val evidence = RunEvidence(137, stopRequested = true, summary = summary)
        assertEquals(RunState.CANCELLED, evidence.state())
        assertEquals(RunReason.USER_CANCEL, evidence.reason())
    }

    @Test fun `nonzero exit with only interrupted results is a process failure`() {
        val root = root(running()).apply { setTerminated() }
        val summary = summarizeJUnit(root, true)
        val evidence = RunEvidence(1, summary = summary)
        assertEquals(RunState.FAILED, evidence.state())
        assertEquals(RunReason.PROCESS_ERROR, evidence.reason())
    }

    @Test fun `final leaves without SDK finish callback stay incomplete`() {
        val root = root(passed()).apply { setFinished() }
        val summary = summarizeJUnit(root, false)
        assertFalse(summary.complete)
        assertEquals(RunState.UNKNOWN, RunEvidence(0, summary = summary).state())
    }
}

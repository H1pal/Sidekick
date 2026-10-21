package dev.sidekick.intellij

import com.intellij.execution.testframework.sm.runner.SMTestProxy
import org.junit.Assert.*
import org.junit.Test

class SMResultSummaryTest {
    @Test fun `IDE ignored tests are excluded from passed count`() {
        val root = SMTestProxy.SMRootTestProxy()
        root.setSuiteStarted()
        val ignored = SMTestProxy("ignored", false, null)
        root.addChild(ignored)
        ignored.setStarted()
        ignored.setTestIgnored("fixture", null)
        root.setFinished()
        val summary = summarizeJUnit(root, true)
        assertEquals(0, summary.passed)
        assertEquals(1, summary.ignored)
        assertTrue(summary.complete)
    }
}

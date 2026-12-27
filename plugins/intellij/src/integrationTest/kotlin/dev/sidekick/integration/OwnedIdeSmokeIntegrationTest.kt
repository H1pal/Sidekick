package dev.sidekick.integration

import com.intellij.ide.starter.driver.engine.runIdeWithDriver
import com.intellij.ide.starter.models.TestCase
import com.intellij.ide.starter.models.IdeInfo
import com.intellij.ide.starter.project.NoProject
import com.intellij.ide.starter.runner.Starter
import com.intellij.tools.ide.starter.product.idea.ultimate.IdeaUltimate
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test
import java.nio.file.Path

class OwnedIdeSmokeIntegrationTest {
    @Test fun ownedIdeStartsAndCloses() {
        val context = OwnedStarter.context("sidekick-owned-smoke", TestCase(OwnedStarter.ide(), NoProject))
        context.runIdeWithDriver().useDriverAndCloseIde {
            assertTrue(isConnected)
        }
        OwnedStarter.assertNoIdeErrors()
    }
}

package dev.sidekick.connection

import com.intellij.openapi.project.Project
import dev.sidekick.core.*
import dev.sidekick.intellij.*
import org.junit.Assert.*
import org.junit.Test
import java.lang.reflect.Proxy
import java.util.UUID

class ProjectLifecycleTest {
    private fun project(): Project {
        val identity=ProjectIdentity()
        val settings=ProjectConnectionSettings().also{it.enabled=true}
        return Proxy.newProxyInstance(Project::class.java.classLoader,arrayOf(Project::class.java)) { _, method, args ->
            when(method.name) {
                "getService" -> when(args!![0]) {ProjectIdentity::class.java -> identity;ProjectConnectionSettings::class.java -> settings;else -> error("Unexpected SDK service lookup")}
                "isDisposed" -> false // SDK may not expose true until all project services finish disposal.
                else -> error("Unexpected SDK call after project lifecycle closed")
            }
        } as Project
    }
    @Test fun `disposed lifecycle cannot enable even before SDK project disposed flag changes`() {
        val lifecycle=BridgeProjectLifecycle(project());lifecycle.dispose()
        assertFalse(lifecycle.enable())
    }
    @Test fun `late observer publication after lifecycle dispose performs no SDK lookup or connection`() {
        val lifecycle=BridgeProjectLifecycle(project());lifecycle.dispose()
        lifecycle.publish(ObservedRun(RunKey(UUID.randomUUID(),UUID.randomUUID(),UUID.randomUUID()),RunState.RUNNING,null,
            startedAt="2026-10-25T01:02:03Z"))
    }
}

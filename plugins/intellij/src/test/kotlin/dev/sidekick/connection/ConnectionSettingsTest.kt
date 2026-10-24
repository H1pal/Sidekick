package dev.sidekick.connection

import org.junit.Assert.*
import org.junit.Test
import java.util.UUID

class ConnectionSettingsTest {
    @Test fun `project opt in defaults false and persisted fields contain only opt in`() {
        val settings=ProjectConnectionSettings()
        assertFalse(settings.enabled)
        settings.loadState(ProjectConnectionSettings.Settings().also{it.enabled=true});assertTrue(settings.enabled)
        assertEquals(listOf("enabled"),settings.state.javaClass.declaredFields.map{it.name})
    }
    @Test fun `application token handle is stable valid UUID metadata with no secret fields`() {
        val metadata=ConnectionMetadata();val handle=metadata.handle()
        assertEquals(handle,metadata.handle());assertEquals(handle.toString(),metadata.state.tokenHandle)
        assertEquals(listOf("tokenHandle"),metadata.state.javaClass.declaredFields.map{it.name})
        val saved=UUID.randomUUID();metadata.loadState(ConnectionMetadata.Metadata().also{it.tokenHandle=saved.toString()})
        assertEquals(saved,metadata.handle())
    }
    @Test fun `invalid persisted token handles are replaced with one stable canonical UUID`() {
        for (invalid in listOf("secret-should-not-be-used-as-service-name","1-1-1-1-1","")) {
            val metadata=ConnectionMetadata();metadata.loadState(ConnectionMetadata.Metadata().also{it.tokenHandle=invalid})
            val handle=metadata.handle();assertEquals(handle,metadata.handle());assertEquals(handle.toString(),metadata.state.tokenHandle)
        }
    }
}

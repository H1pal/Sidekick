package dev.sidekick.connection

import com.intellij.openapi.components.*
import java.util.UUID

@State(name = "SidekickConnectionMetadata", storages = [Storage("sidekick.xml")])
@Service(Service.Level.APP)
class ConnectionMetadata : PersistentStateComponent<ConnectionMetadata.Metadata> {
    class Metadata { var tokenHandle: String = UUID.randomUUID().toString() }
    private var metadata = Metadata()
    override fun getState() = metadata
    override fun loadState(state: Metadata) { metadata = state }
    @Synchronized fun handle(): UUID {
        val text = metadata.tokenHandle
        val uuid = if (Regex("[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}").matches(text))
            UUID.fromString(text) else UUID.randomUUID()
        metadata.tokenHandle = uuid.toString()
        return uuid
    }
}

@State(name = "SidekickProjectConnection", storages = [Storage(StoragePathMacros.WORKSPACE_FILE)])
@Service(Service.Level.PROJECT)
class ProjectConnectionSettings : PersistentStateComponent<ProjectConnectionSettings.Settings> {
    class Settings { var enabled: Boolean = false }
    private var settings = Settings()
    override fun getState() = settings
    override fun loadState(state: Settings) { settings = state }
    var enabled: Boolean
        get() = settings.enabled
        set(value) { settings.enabled = value }
}

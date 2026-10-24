package dev.sidekick.transport

import com.google.gson.*
import com.google.gson.stream.JsonReader
import com.google.gson.stream.JsonToken
import java.io.StringReader
import java.nio.ByteBuffer
import java.nio.charset.CodingErrorAction
import java.util.UUID

/** Explicit SDK Gson mappings keep reflection and coercion out of the wire boundary. */
internal object BridgeJson {
    private val uuidPattern = Regex("[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}")
    fun utf8(bytes: ByteArray, failure: BridgeFailure = BridgeFailure.INVALID_RESPONSE): String = try {
        if (bytes.any { it == 0.toByte() }) fail(failure)
        Charsets.UTF_8.newDecoder().onMalformedInput(CodingErrorAction.REPORT).onUnmappableCharacter(CodingErrorAction.REPORT)
            .decode(ByteBuffer.wrap(bytes)).toString()
    } catch (_: java.nio.charset.CharacterCodingException) { fail(failure) }

    fun root(source: String, failure: BridgeFailure = BridgeFailure.INVALID_RESPONSE): JsonObject {
        try {
            JsonReader(StringReader(source)).use { reader ->
                reader.strictness = Strictness.STRICT
                if (reader.peek() == JsonToken.END_DOCUMENT) fail(failure)
                val value = JsonParser.parseReader(reader)
                if (reader.peek() != JsonToken.END_DOCUMENT || !value.isJsonObject) fail(failure)
                return value.asJsonObject
            }
        } catch (_: JsonParseException) { fail(failure) }
        catch (_: java.io.IOException) { fail(failure) }
    }
    fun required(root: JsonObject, key: String): JsonElement = root[key] ?: fail()
    fun text(value: JsonElement): String {
        if (!value.isJsonPrimitive || !value.asJsonPrimitive.isString) fail()
        return value.asString
    }
    fun integer(value: JsonElement): Long {
        if (!value.isJsonPrimitive || !value.asJsonPrimitive.isNumber) fail()
        return try { value.asBigDecimal.longValueExact() }
        catch (_: ArithmeticException) { fail() } catch (_: NumberFormatException) { fail() }
    }
    fun uuid(value: JsonElement): UUID {
        val text = text(value)
        if (!uuidPattern.matches(text)) fail()
        return UUID.fromString(text)
    }
    fun displayText(value: String, failure: BridgeFailure = BridgeFailure.INVALID_RESPONSE): String {
        var count = 0
        var index = 0
        while (index < value.length) {
            val c = value[index]
            if (c.code < 32 || c.code in 127..159) fail(failure)
            if (c.isHighSurrogate()) {
                if (index + 1 >= value.length || !value[index + 1].isLowSurrogate()) fail(failure)
                index += 2
            } else {
                if (c.isLowSurrogate()) fail(failure)
                index++
            }
            if (++count > 120) fail(failure)
        }
        if (count == 0) fail(failure)
        return value
    }
    fun health(source: String): BridgeHealth {
        val root = root(source)
        val protocol = integer(required(root, "protocol_version"))
        if (protocol != 1L) fail(BridgeFailure.PROTOCOL_MISMATCH)
        return BridgeHealth(1, uuid(required(root, "server_instance_id")), displayText(text(required(root, "app_version"))))
    }
    fun registration(value: BridgeRegistration): String {
        if (value.protocolVersion != 1) fail(BridgeFailure.PROTOCOL_MISMATCH)
        displayText(value.pluginVersion, BridgeFailure.INVALID_REQUEST)
        displayText(value.ideBuild, BridgeFailure.INVALID_REQUEST)
        if (value.capabilities.size > 2 || value.capabilities.distinct().size != value.capabilities.size) fail(BridgeFailure.INVALID_REQUEST)
        return JsonObject().apply {
            addProperty("client_instance_id", value.clientInstanceId.toString())
            addProperty("plugin_version", value.pluginVersion); addProperty("ide_build", value.ideBuild)
            addProperty("protocol_version", value.protocolVersion)
            add("capabilities", JsonArray().apply { value.capabilities.forEach { add(it.wireValue) } })
        }.toString()
    }
    fun session(source: String): BridgeSession {
        val root = root(source)
        val heartbeat = integer(required(root, "heartbeat_interval_seconds"))
        val stale = integer(required(root, "stale_after_seconds"))
        if (heartbeat != 15L || stale != 45L) fail()
        return BridgeSession(uuid(required(root, "session_id")), uuid(required(root, "connector_id")),
            uuid(required(root, "server_instance_id")), 15, 45)
    }
    fun fail(failure: BridgeFailure = BridgeFailure.INVALID_RESPONSE): Nothing = throw BridgeClientException(failure)
}

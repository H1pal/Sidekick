package dev.sidekick.transport

import java.util.UUID

enum class BridgeFailure {
    INVALID_TOKEN, INVALID_DISCOVERY, DISCOVERY_UNAVAILABLE, UNSUPPORTED_PLATFORM, PROTOCOL_MISMATCH, SERVER_INSTANCE_CHANGED,
    CREDENTIALS_UNAVAILABLE, INVALID_REQUEST, INVALID_RESPONSE, RESPONSE_TOO_LARGE, TIMEOUT, IO_FAILURE, CLOSED, HTTP_ERROR
}
enum class RetryAction { STOP, AUTHENTICATE, RESYNC, REGISTER, REDISCOVER, RATE_LIMITED, TRANSIENT }
class BridgeClientException(
    val code: BridgeFailure, val retry: RetryAction = RetryAction.STOP,
    val httpStatus: Int? = null, val retryAfterSeconds: Long? = null
) : Exception(code.name)
class BridgeToken private constructor(private val secret: String) {
    internal fun value(): String = secret
    override fun toString(): String = "BridgeToken([REDACTED])"
    companion object {
        fun parse(value: String): BridgeToken {
            if (!Regex("[0-9a-f]{64}").matches(value)) throw BridgeClientException(BridgeFailure.INVALID_TOKEN)
            return BridgeToken(value)
        }
    }
}
data class BridgeDiscovery(val port: Int, val serverInstanceId: UUID, val protocolVersion: Int = 1) {
    init {
        if (port !in 1..65535) throw BridgeClientException(BridgeFailure.INVALID_DISCOVERY)
        if (protocolVersion != 1) throw BridgeClientException(BridgeFailure.PROTOCOL_MISMATCH)
    }
}
data class BridgeHealth(val protocolVersion: Int, val serverInstanceId: UUID, val appVersion: String)
enum class BridgeCapability(val wireValue: String) { JUNIT_STATUS("junit_status"), OPEN_RUN_RESULT("open_run_result") }
data class BridgeRegistration(
    val clientInstanceId: UUID, val pluginVersion: String, val ideBuild: String,
    val protocolVersion: Int = 1, val capabilities: List<BridgeCapability> = emptyList()
)
data class BridgeSession(
    val sessionId: UUID, val connectorId: UUID, val serverInstanceId: UUID,
    val heartbeatIntervalSeconds: Int, val staleAfterSeconds: Int
)

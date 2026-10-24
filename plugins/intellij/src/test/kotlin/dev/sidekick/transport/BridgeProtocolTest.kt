package dev.sidekick.transport

import com.google.gson.JsonParser
import org.junit.Assert.*
import org.junit.Test
import java.util.UUID

class BridgeProtocolTest {
    private val server = "90000000-0000-4000-8000-000000000001"
    private val health = """{"protocol_version":1,"server_instance_id":"$server","app_version":"0.1"}"""
    private val session = """{"session_id":"60000000-0000-4000-8000-000000000001","connector_id":"70000000-0000-4000-8000-000000000001","server_instance_id":"$server","heartbeat_interval_seconds":15,"stale_after_seconds":45}"""

    @Test fun `shared health fixture decodes to the agreed server identity`() {
        assertEquals(BridgeHealth(1, UUID.fromString(server), "0.1-test"), BridgeJson.health(fixture("health")))
    }

    @Test fun `registration encoding matches the shared request fixture`() {
        val registration = BridgeRegistration(UUID.fromString("80000000-0000-4000-8000-000000000001"),
            "0.1-test", "261.1", capabilities = listOf(BridgeCapability.JUNIT_STATUS, BridgeCapability.OPEN_RUN_RESULT))
        assertEquals(JsonParser.parseString(fixture("session-register-request")),
            JsonParser.parseString(BridgeJson.registration(registration)))
    }

    @Test fun `shared registration response fixture decodes all session lease fields`() {
        val expected = BridgeSession(UUID.fromString("60000000-0000-4000-8000-000000000001"),
            UUID.fromString("70000000-0000-4000-8000-000000000001"), UUID.fromString(server), 15, 45)
        assertEquals(expected, BridgeJson.session(fixture("session-register-response")))
    }

    @Test fun `health requires exact primitive types valid UUID and scalar text`() {
        for (source in listOf("", "{", "[]", "null", "{'protocol_version':1}", health + " {}", health.replace("1,", "\"1\","),
            health.replace("1,", "true,"), health.replace(server, "1-1-1-1-1"), health.replace("\"0.1\"", "null"),
            health.replace("\"0.1\"", "42"), health.replace("0.1", ""), health.replace("0.1", "x\\u0000y"), health.replace("0.1", "x".repeat(121)))) {
            assertEquals(BridgeFailure.INVALID_RESPONSE, failure { BridgeJson.health(source) }.code)
        }
        assertEquals(BridgeFailure.PROTOCOL_MISMATCH, failure { BridgeJson.health(health.replace("1,", "2,")) }.code)
        assertEquals(BridgeJson.health(health), BridgeJson.health(health.dropLast(1) + ",\"future\":{}}"))
        assertEquals(BridgeJson.health(health), BridgeJson.health(health.replace("1,", "1e0,")))
    }

    @Test fun `registration preserves scalar contents and rejects duplicate capabilities or invalid fields`() {
        val registration = BridgeRegistration(UUID.randomUUID(), "🐾".repeat(120), "e\u0301".repeat(60),
            capabilities = listOf(BridgeCapability.JUNIT_STATUS, BridgeCapability.OPEN_RUN_RESULT))
        val encoded = JsonParser.parseString(BridgeJson.registration(registration)).asJsonObject
        assertEquals(registration.clientInstanceId.toString(), encoded["client_instance_id"].asString)
        assertEquals(registration.pluginVersion, encoded["plugin_version"].asString)
        assertEquals(2, encoded.getAsJsonArray("capabilities").size())
        for (name in listOf("", "a".repeat(121), "x\u0000", "x\u009f", "e\u0301".repeat(120), String(charArrayOf('\uD800')))) {
            assertEquals(BridgeFailure.INVALID_REQUEST, failure { BridgeJson.registration(registration.copy(pluginVersion = name)) }.code)
            assertEquals(BridgeFailure.INVALID_REQUEST, failure { BridgeJson.registration(registration.copy(ideBuild = name)) }.code)
        }
        assertEquals(BridgeFailure.INVALID_REQUEST, failure { BridgeJson.registration(registration.copy(capabilities = listOf(BridgeCapability.JUNIT_STATUS, BridgeCapability.JUNIT_STATUS))) }.code)
        assertEquals(BridgeFailure.PROTOCOL_MISMATCH, failure { BridgeJson.registration(registration.copy(protocolVersion = 2)) }.code)
        assertEquals(0, JsonParser.parseString(BridgeJson.registration(registration.copy(capabilities = emptyList()))).asJsonObject.getAsJsonArray("capabilities").size())
    }

    @Test fun `session responses require exact IDs and fixed heartbeat and stale values`() {
        for (source in listOf("{}", session.replace("15,", "14,"), session.replace("45}", "46}"), session.replace("15,", "\"15\","),
            session.replace("45}", "true}"), session.replace(server, "bad-uuid"), session.replace("15,", "15.5,"), session.replace("45}", "9223372036854775808}"))) {
            assertEquals(BridgeFailure.INVALID_RESPONSE, failure { BridgeJson.session(source) }.code)
        }
        assertEquals(BridgeJson.session(session), BridgeJson.session(session.replace("15,", "15.0,").replace("45}", "45e0}")))
        assertEquals(BridgeJson.session(session), BridgeJson.session(session.dropLast(1) + ",\"future\":true}"))
    }

    @Test fun `retry classifications distinguish auth resync registration rate limit and transient failures`() {
        fun body(code: String) = """{"error":{"code":"$code","message":"secret-server-detail"}}"""
        for ((status, code, action) in listOf(
            Triple(401, "UNAUTHORIZED", RetryAction.AUTHENTICATE), Triple(409, "RESYNC_REQUIRED", RetryAction.RESYNC),
            Triple(409, "SEQUENCE_CONFLICT", RetryAction.STOP), Triple(409, "IDEMPOTENCY_CONFLICT", RetryAction.STOP),
            Triple(410, "SESSION_EXPIRED", RetryAction.REGISTER), Triple(429, "RATE_LIMITED", RetryAction.RATE_LIMITED),
            Triple(500, "INTERNAL_ERROR", RetryAction.TRANSIENT), Triple(403, "OWNERSHIP_DENIED", RetryAction.STOP),
            Triple(422, "VALIDATION_FAILED", RetryAction.STOP))) {
            val error = BridgeRetry.error(status, body(code), "3")
            assertEquals(action, error.retry); assertEquals(status, error.httpStatus)
            assertEquals(error.code.name, error.message); assertNull(error.cause)
            assertFalse(error.toString().contains("secret-server-detail"))
        }
        assertEquals(BridgeFailure.PROTOCOL_MISMATCH, BridgeRetry.error(409, body("PROTOCOL_MISMATCH"), null).code)
        assertEquals(3L, BridgeRetry.error(429, body("RATE_LIMITED"), "3").retryAfterSeconds)
        for (invalid in listOf("-1", "1.5", " 1", "١", "9223372036854775808", "Wed, 21 Oct 2015 07:28:00 GMT")) {
            assertNull(BridgeRetry.error(429, body("RATE_LIMITED"), invalid).retryAfterSeconds)
        }
    }

    private fun fixture(name: String): String = checkNotNull(javaClass.getResourceAsStream("/$name.json")) {
        "Missing shared contract fixture: $name"
    }.use { BridgeJson.utf8(it.readBytes()) }

    private fun failure(action: () -> Any): BridgeClientException = assertThrows(BridgeClientException::class.java) { action() }
}

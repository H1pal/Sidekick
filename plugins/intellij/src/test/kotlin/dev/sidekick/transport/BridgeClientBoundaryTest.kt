package dev.sidekick.transport

import com.google.gson.JsonParser
import dev.sidekick.contract.*
import kotlinx.coroutines.*
import org.junit.Assert.*
import org.junit.Test
import java.net.*
import java.time.Duration
import java.util.UUID
import java.util.concurrent.CompletableFuture
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicInteger

class BridgeClientBoundaryTest {
    private val serverId = UUID.fromString("90000000-0000-4000-8000-000000000001")
    private val sessionId = UUID.fromString("60000000-0000-4000-8000-000000000001")
    private val connectorId = UUID.fromString("70000000-0000-4000-8000-000000000001")
    private val token = BridgeToken.parse("a".repeat(64))
    private val health = """{"protocol_version":1,"server_instance_id":"$serverId","app_version":"0.1"}"""
    private val session = """{"session_id":"$sessionId","connector_id":"$connectorId","server_instance_id":"$serverId","heartbeat_interval_seconds":15,"stale_after_seconds":45}"""

    @Test fun `registration sends one idempotency header exact body and accepts created or replayed sessions`() = runBlocking<Unit> {
        val registration = BridgeRegistration(UUID.randomUUID(), "0.1-test", "262.10315.125", capabilities = listOf(BridgeCapability.JUNIT_STATUS))
        val key = registration.clientInstanceId.toString()
        for (status in listOf(201, 200)) FakeBridge { it.reply(status, session.toByteArray()) }.use { server ->
            client(server, this).use { client ->
                assertEquals(BridgeSession(sessionId, connectorId, serverId, 15, 45), client.register(registration, key))
                val request = server.request.get(3, TimeUnit.SECONDS)
                assertEquals("POST /v1/sessions HTTP/1.1", request.lines().first())
                assertEquals(1, request.lines().count { it.startsWith("Idempotency-Key:", ignoreCase = true) })
                assertTrue(request.contains("Idempotency-Key: $key", ignoreCase = true))
                assertTrue(request.contains("Content-Type: application/json; charset=utf-8", ignoreCase = true))
                assertEquals(JsonParser.parseString(BridgeJson.registration(registration)), JsonParser.parseString(request.substringAfter("\r\n\r\n")))
            }
        }
    }

    @Test fun `heartbeat is an empty POST and snapshot and events use the shared typed codec`() = runBlocking<Unit> {
        FakeBridge { it.reply(204, byteArrayOf()) }.use { server ->
            client(server, this).use { client ->
                client.heartbeat(sessionId)
                val request = server.request.get(3, TimeUnit.SECONDS)
                assertEquals("POST /v1/sessions/$sessionId/heartbeat HTTP/1.1", request.lines().first())
                assertTrue(request.contains("Content-Length: 0", ignoreCase = true))
                assertEquals("", request.substringAfter("\r\n\r\n"))
            }
        }
        FakeBridge { it.reply(200, """{"accepted_event_ids":[],"duplicate_event_ids":[],"ignored_event_ids":[]}""".toByteArray()) }.use { server ->
            client(server, this).use { client ->
                assertEquals(WireEventReceipt(emptyList(), emptyList(), emptyList()), client.events(sessionId, WireEventBatch(emptyList())))
                val request = server.request.get(3, TimeUnit.SECONDS)
                assertEquals("POST /v1/sessions/$sessionId/events HTTP/1.1", request.lines().first())
                assertEquals("{\"events\":[]}", request.substringAfter("\r\n\r\n"))
            }
        }
        val snapshot = WireSnapshot(UUID.randomUUID(), emptyList(), emptyList())
        FakeBridge { it.reply(200, """{"accepted_run_ids":[],"ignored_run_ids":[]}""".toByteArray()) }.use { server ->
            client(server, this).use { client ->
                assertEquals(WireSnapshotReceipt(emptyList(), emptyList()), client.snapshot(sessionId, snapshot))
                val request = server.request.get(3, TimeUnit.SECONDS)
                assertEquals("PUT /v1/sessions/$sessionId/snapshot HTTP/1.1", request.lines().first())
                assertEquals(JsonParser.parseString(RunWireCodec.encode(snapshot)), JsonParser.parseString(request.substringAfter("\r\n\r\n")))
            }
        }
    }

    @Test fun `health and registration reject a different server instance without reusing its session`() = runBlocking<Unit> {
        val other = UUID.randomUUID().toString()
        for (register in listOf(false, true)) FakeBridge { it.reply(if (register) 201 else 200, (if (register) session else health).replace(serverId.toString(), other).toByteArray()) }.use { server ->
            client(server, this).use { client ->
                val error = expectFailure {
                    if (register) client.register(BridgeRegistration(UUID.randomUUID(), "0.1", "262"), "key") else client.health()
                }
                assertEquals(BridgeFailure.SERVER_INSTANCE_CHANGED, error.code)
                assertEquals(RetryAction.REDISCOVER, error.retry)
                assertEquals(BridgeFailure.CLOSED, expectFailure { client.heartbeat(sessionId) }.code)
            }
        }
    }

    @Test fun `malformed JSON UTF16 UTF32 raw NUL and wrong media types are rejected over TCP`() = runBlocking<Unit> {
        val invalid = listOf("{}".toByteArray(), "{'protocol_version':1}".toByteArray(), (health + " {}").toByteArray(),
            health.toByteArray(Charsets.UTF_16LE), health.toByteArray(Charsets.UTF_16BE), health.toByteArray(Charsets.UTF_16),
            byteArrayOf(0, 0, 0xfe.toByte(), 0xff.toByte()), byteArrayOf(0xff.toByte(), 0xfe.toByte(), 0, 0),
            (health.dropLast(1) + ",\"future\":\"x\u0000y\"}").toByteArray())
        for (body in invalid) FakeBridge { it.reply(200, body) }.use { server ->
            client(server, this).use { client -> assertEquals(BridgeFailure.INVALID_RESPONSE, expectFailure { client.health() }.code) }
        }
        val escaped = health.dropLast(1) + ",\"future\":\"x\\u0000y\"}"
        FakeBridge { it.reply(200, escaped.toByteArray()) }.use { server ->
            client(server, this).use { client -> assertEquals("0.1", client.health().appVersion) }
        }
        for (type in listOf("text/plain", "application/json; charset=utf-16", "application/json\r\nContent-Type: application/json", "")) {
            FakeBridge { socket -> socket.getOutputStream().apply {
                write("HTTP/1.1 200 OK\r\nContent-Type: $type\r\nContent-Length: ${health.toByteArray().size}\r\nConnection: close\r\n\r\n$health".toByteArray()); flush()
            } }.use { server -> client(server, this).use { client -> assertEquals(BridgeFailure.INVALID_RESPONSE, expectFailure { client.health() }.code) } }
        }
    }

    @Test fun `exactly 64 KiB succeeds and a declared response above the limit is rejected`() = runBlocking<Unit> {
        for (size in listOf(65536, 65537)) {
            val body = (health + " ".repeat(size - health.toByteArray().size)).toByteArray()
            FakeBridge { it.reply(200, body) }.use { server ->
                client(server, this).use { client ->
                    if (size == 65536) assertEquals("0.1", client.health().appVersion)
                    else assertEquals(BridgeFailure.RESPONSE_TOO_LARGE, expectFailure { client.health() }.code)
                }
            }
        }
    }

    @Test fun `ambient proxy is never consulted`() = runBlocking<Unit> {
        val previous = ProxySelector.getDefault()
        val calls = AtomicInteger()
        try {
            ProxySelector.setDefault(object : ProxySelector() {
                override fun select(uri: URI): List<Proxy> { calls.incrementAndGet(); return listOf(Proxy(Proxy.Type.HTTP, InetSocketAddress("127.0.0.1", 1))) }
                override fun connectFailed(uri: URI, sa: SocketAddress, ioe: java.io.IOException) { calls.incrementAndGet() }
            })
            FakeBridge { it.reply(200, health.toByteArray()) }.use { server -> client(server, this).use { assertEquals("0.1", it.health().appVersion) } }
            assertEquals(0, calls.get())
        } finally { ProxySelector.setDefault(previous) }
    }

    @Test fun `HTTP status classification is typed and never includes server messages`() = runBlocking<Unit> {
        for ((status, code, action) in listOf(Triple(401, "UNAUTHORIZED", RetryAction.AUTHENTICATE), Triple(409, "RESYNC_REQUIRED", RetryAction.RESYNC),
            Triple(410, "SESSION_EXPIRED", RetryAction.REGISTER), Triple(429, "RATE_LIMITED", RetryAction.RATE_LIMITED), Triple(500, "INTERNAL_ERROR", RetryAction.TRANSIENT))) {
            val body = """{"error":{"code":"$code","message":"secret-server-body"}}"""
            FakeBridge { it.reply(status, body.toByteArray(), "Retry-After: 7\r\n") }.use { server ->
                client(server, this).use { client ->
                    val error = expectFailure { client.health() }
                    assertEquals(action, error.retry); assertEquals(status, error.httpStatus)
                    assertEquals(if (status == 429) 7L else null, error.retryAfterSeconds)
                    assertFalse(error.toString().contains("secret-server-body"))
                }
            }
        }
    }

    @Test fun `malformed error bodies preserve status based recovery without exposing the body`() = runBlocking<Unit> {
        for ((status, action) in listOf(401 to RetryAction.AUTHENTICATE, 410 to RetryAction.REGISTER,
            429 to RetryAction.RATE_LIMITED, 500 to RetryAction.TRANSIENT, 409 to RetryAction.STOP)) {
            for (body in listOf("{secret-invalid-json".toByteArray(), byteArrayOf(0xc3.toByte(), 0x28))) {
                FakeBridge { it.reply(status, body) }.use { server ->
                    client(server, this).use { client ->
                        val error = expectFailure { client.health() }
                        assertEquals(BridgeFailure.INVALID_RESPONSE, error.code)
                        assertEquals(action, error.retry)
                        assertEquals(status, error.httpStatus)
                    }
                }
            }
        }
    }

    @Test fun `invalid rate limit responses preserve valid retry after over TCP`() = runBlocking<Unit> {
        val malformed = "{secret-invalid-json".toByteArray()
        val cases = listOf(
            Triple("application/json", malformed, "7"),
            Triple("application/json", byteArrayOf(0xc3.toByte(), 0x28), "7"),
            Triple("text/plain", """{"error":{"code":"RATE_LIMITED"}}""".toByteArray(), "7"),
            Triple("application/json", malformed, null),
            Triple("application/json", malformed, "-1")
        )
        for ((type, body, retryAfter) in cases) {
            val retryHeader = retryAfter?.let { "Retry-After: $it\r\n" }.orEmpty()
            FakeBridge { socket ->
                socket.getOutputStream().apply {
                    write(("HTTP/1.1 429 Test\r\nContent-Type: $type\r\nContent-Length: ${body.size}\r\n" +
                        "Connection: close\r\n${retryHeader}\r\n").toByteArray())
                    write(body)
                    flush()
                }
            }.use { server ->
                client(server, this).use { client ->
                    val error = expectFailure { client.health() }
                    assertEquals(BridgeFailure.INVALID_RESPONSE, error.code)
                    assertEquals(RetryAction.RATE_LIMITED, error.retry)
                    assertEquals(429, error.httpStatus)
                    assertEquals(if (retryAfter == "7") 7L else null, error.retryAfterSeconds)
                }
            }
        }
    }

    @Test fun `caller cancellation closes its actual TCP exchange and remains cancellation`() = runBlocking<Unit> {
        val started = CompletableFuture<Unit>()
        val peerClosed = CompletableFuture<Boolean>()
        FakeBridge { socket -> stalled(socket, started, peerClosed) }.use { server ->
            client(server, this).use { client ->
                val request = async(Dispatchers.Default) { client.health() }
                withContext(Dispatchers.IO) { started.get(3, TimeUnit.SECONDS) }
                request.cancelAndJoin()
                assertTrue(withContext(Dispatchers.IO) { peerClosed.get(3, TimeUnit.SECONDS) })
                assertTrue(request.isCancelled)
            }
        }
    }

    @Test fun `dispose and owner cancellation terminate active exchanges and reject later requests`() = runBlocking<Unit> {
        for (cancelOwner in listOf(false, true)) {
            val owner = CoroutineScope(SupervisorJob() + Dispatchers.Default)
            val started = CompletableFuture<Unit>()
            val peerClosed = CompletableFuture<Boolean>()
            try {
                FakeBridge { socket -> stalled(socket, started, peerClosed) }.use { server ->
                    client(server, owner).use { client ->
                        val request = async(Dispatchers.Default) { expectFailure { client.health() } }
                        withContext(Dispatchers.IO) { started.get(3, TimeUnit.SECONDS) }
                        if (cancelOwner) owner.cancel() else client.close()
                        assertEquals(BridgeFailure.CLOSED, withTimeout(3000) { request.await() }.code)
                        assertTrue(withContext(Dispatchers.IO) { peerClosed.get(3, TimeUnit.SECONDS) })
                        assertEquals(BridgeFailure.CLOSED, expectFailure { client.health() }.code)
                    }
                }
            } finally { owner.cancel() }
        }
    }

    @Test fun `outer cancellation deadline is not converted into a transport failure`() = runBlocking<Unit> {
        val started = CompletableFuture<Unit>()
        val peerClosed = CompletableFuture<Boolean>()
        FakeBridge { socket -> stalled(socket, started, peerClosed) }.use { server ->
            client(server, this).use { client ->
                val request = async(Dispatchers.Default) { runCatching { withTimeout(200) { client.health() } } }
                val failure = request.await().exceptionOrNull()
                assertTrue(failure is TimeoutCancellationException)
            }
        }
    }

    @Test fun `oversized request and invalid idempotency key fail before opening TCP`() = runBlocking<Unit> {
        ServerSocket(0, 1, InetAddress.getByName("127.0.0.1")).use { server ->
            server.soTimeout = 150
            BridgeClient(BridgeDiscovery(server.localPort, serverId), token, this).use { client ->
                val project = UUID.randomUUID()
                val snapshot = WireSnapshot(UUID.randomUUID(), listOf(WireProject(project, "Project")), (1..200).map {
                    WireSnapshotEntry(UUID(0, it.toLong()), project, "🐾".repeat(120), 1, WireRunStatus.RUNNING, "2026-10-18T03:10:00Z")
                })
                assertEquals(BridgeFailure.INVALID_REQUEST, expectFailure { client.snapshot(sessionId, snapshot) }.code)
                for (key in listOf("", "a".repeat(121), "bad key", "x\r\nInjected: yes", "한글")) {
                    assertEquals(BridgeFailure.INVALID_REQUEST, expectFailure { client.register(BridgeRegistration(UUID.randomUUID(), "0.1", "262"), key) }.code)
                }
                assertThrows(SocketTimeoutException::class.java) { server.accept().close() }
            }
        }
    }

    private fun client(server: FakeBridge, owner: CoroutineScope) = BridgeClient(BridgeDiscovery(server.port, serverId), token, owner)
    private fun stalled(socket: Socket, started: CompletableFuture<Unit>, peerClosed: CompletableFuture<Boolean>) {
        try {
            socket.getOutputStream().apply { write("HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: 1000\r\n\r\n{".toByteArray()); flush() }
            started.complete(Unit)
            peerClosed.complete(socket.getInputStream().read() == -1)
        } catch (_: SocketException) { peerClosed.complete(true) }
    }
}

internal suspend fun expectFailure(action: suspend () -> Any): BridgeClientException {
    try { action(); fail("Expected safe failure") } catch (error: BridgeClientException) {
        assertEquals(error.code.name, error.message); assertNull(error.cause); return error
    }
    error("unreachable")
}

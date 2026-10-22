package dev.sidekick.transport

import kotlinx.coroutines.*
import org.junit.Assert.*
import org.junit.Test
import java.net.InetAddress
import java.net.ServerSocket
import java.net.Socket
import java.time.Duration
import java.util.UUID
import java.util.concurrent.CompletableFuture
import java.util.concurrent.TimeUnit

class BridgeClientTest {
    private val serverId = UUID.fromString("90000000-0000-4000-8000-000000000001")
    private val token = BridgeToken.parse("a".repeat(64))
    private val healthJson = """{"protocol_version":1,"server_instance_id":"$serverId","app_version":"0.1-test"}"""

    @Test fun `health uses exact loopback authority fixed headers and typed body`() = runBlocking<Unit> {
        FakeBridge { socket -> socket.reply(200, healthJson.toByteArray()) }.use { server ->
            BridgeClient(BridgeDiscovery(server.port, serverId), token, this).use { client ->
                assertEquals(BridgeHealth(1, serverId, "0.1-test"), client.health())
                val request = server.request.get(3, TimeUnit.SECONDS)
                assertEquals("GET /v1/health HTTP/1.1", request.lines().first())
                assertTrue(request.contains("Host: 127.0.0.1:${server.port}", ignoreCase = true))
                assertTrue(request.contains("Authorization: Bearer ${"a".repeat(64)}", ignoreCase = true))
                assertTrue(request.contains("Accept: application/json", ignoreCase = true))
            }
        }
    }

    @Test fun `redirect never contacts another listener`() = runBlocking<Unit> {
        ServerSocket(0, 1, InetAddress.getByName("127.0.0.1")).use { target ->
            target.soTimeout = 250
            FakeBridge { socket -> socket.reply(302, byteArrayOf(), "Location: http://127.0.0.1:${target.localPort}/steal\r\n") }.use { server ->
                BridgeClient(BridgeDiscovery(server.port, serverId), token, this).use { client ->
                    val error = failure { client.health() }
                    assertEquals(BridgeFailure.HTTP_ERROR, error.code)
                    assertEquals(RetryAction.STOP, error.retry)
                }
                assertThrows(java.net.SocketTimeoutException::class.java) { target.accept().close() }
            }
        }
    }

    @Test fun `chunked oversized response and invalid UTF8 never become JSON`() = runBlocking<Unit> {
        FakeBridge { socket ->
            val out = socket.getOutputStream()
            out.write("HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nTransfer-Encoding: chunked\r\nConnection: close\r\n\r\n10001\r\n".toByteArray())
            out.write(ByteArray(65537) { 'x'.code.toByte() }); out.write("\r\n0\r\n\r\n".toByteArray()); out.flush()
        }.use { server ->
            BridgeClient(BridgeDiscovery(server.port, serverId), token, this).use { client ->
                assertEquals(BridgeFailure.RESPONSE_TOO_LARGE, failure { client.health() }.code)
            }
        }
        FakeBridge { it.reply(200, byteArrayOf(0xc3.toByte(), 0x28)) }.use { server ->
            BridgeClient(BridgeDiscovery(server.port, serverId), token, this).use { client ->
                assertEquals(BridgeFailure.INVALID_RESPONSE, failure { client.health() }.code)
            }
        }
    }

    @Test fun `deadline covers response body after headers`() = runBlocking<Unit> {
        FakeBridge { socket ->
            socket.getOutputStream().apply { write("HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: 500\r\n\r\n{".toByteArray()); flush() }
            Thread.sleep(700)
        }.use { server ->
            BridgeClient(BridgeDiscovery(server.port, serverId), token, this, Duration.ofMillis(150)).use { client ->
                assertEquals(BridgeFailure.TIMEOUT, failure { client.health() }.code)
            }
        }
    }

    private suspend fun failure(action: suspend () -> Any): BridgeClientException {
        try { action(); fail("Expected safe failure") } catch (error: BridgeClientException) {
            assertEquals(error.code.name, error.message); assertNull(error.cause); assertFalse(error.toString().contains(token.value()))
            return error
        }
        error("unreachable")
    }
}

internal class FakeBridge(private val answer: (Socket) -> Unit) : AutoCloseable {
    private val listener = ServerSocket(0, 10, InetAddress.getByName("127.0.0.1"))
    val port: Int = listener.localPort
    val request = CompletableFuture<String>()
    private var connection: Socket? = null
    private val thread = Thread({
        try {
            listener.accept().use { socket ->
                connection = socket
                socket.soTimeout = 3000
                val input = socket.getInputStream()
                val header = StringBuilder()
                while (!header.endsWith("\r\n\r\n")) {
                    val value = input.read()
                    if (value < 0 || header.length > 8192) error("Missing request headers")
                    header.append(value.toChar())
                }
                val length = Regex("(?im)^content-length: ([0-9]+)\\r?$").find(header)?.groupValues?.get(1)?.toInt() ?: 0
                val body = input.readNBytes(length)
                request.complete(header.toString() + body.toString(Charsets.UTF_8))
                answer(socket)
            }
        } catch (error: Exception) { request.completeExceptionally(error) }
    }, "sidekick-fake-bridge").apply { isDaemon = true; start() }
    override fun close() { listener.close(); connection?.close(); thread.interrupt(); thread.join(1000) }
}
internal fun Socket.reply(status: Int, body: ByteArray, extraHeaders: String = "") {
    getOutputStream().apply {
        write("HTTP/1.1 $status Test\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: ${body.size}\r\nConnection: close\r\n$extraHeaders\r\n".toByteArray())
        write(body); flush()
    }
}

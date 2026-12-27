package dev.sidekick.transport

import dev.sidekick.contract.*
import kotlinx.coroutines.*
import java.net.URI
import java.net.http.HttpClient
import java.net.http.HttpRequest
import java.net.http.HttpResponse
import java.nio.ByteBuffer
import java.time.Duration
import java.util.UUID
import java.util.concurrent.CompletableFuture
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

/** Explicitly constructed by its future service; never owns the caller's coroutine scope. */
class BridgeClient(
    private val discovery: BridgeDiscovery, private val token: BridgeToken,
    owner: CoroutineScope, private val timeout: Duration = Duration.ofSeconds(5)
) : AutoCloseable {
    private val requestTimeoutMillis = try {
        timeout.toMillis().also { if (it <= 0) BridgeJson.fail(BridgeFailure.INVALID_REQUEST) }
    } catch (_: ArithmeticException) { BridgeJson.fail(BridgeFailure.INVALID_REQUEST) }
    private val closed = AtomicBoolean(false)
    private val active = ConcurrentHashMap.newKeySet<CompletableFuture<*>>()
    private val http = HttpClient.newBuilder().version(HttpClient.Version.HTTP_1_1)
        .followRedirects(HttpClient.Redirect.NEVER).proxy(HttpClient.Builder.NO_PROXY)
        .connectTimeout(Duration.ofSeconds(2)).build()
    private var ownerHandle: DisposableHandle? = null
    init {
        ownerHandle = owner.coroutineContext[Job]?.invokeOnCompletion { close() }
        if (closed.get()) ownerHandle?.dispose()
    }

    suspend fun health(): BridgeHealth = BridgeJson.health(exchange("health", "GET", null, setOf(200))).also {
        sameServer(it.serverInstanceId)
    }

    suspend fun register(registration: BridgeRegistration, idempotencyKey: String): BridgeSession {
        if (idempotencyKey.length !in 1..120 || idempotencyKey.any { it.code !in 33..126 }) BridgeJson.fail(BridgeFailure.INVALID_REQUEST)
        return BridgeJson.session(exchange("sessions", "POST", BridgeJson.registration(registration), setOf(200, 201), idempotencyKey))
            .also { sameServer(it.serverInstanceId) }
    }

    suspend fun heartbeat(sessionId: UUID) {
        val result = exchange("sessions/$sessionId/heartbeat", "POST", null, setOf(204))
        if (result.isNotEmpty()) BridgeJson.fail()
    }

    suspend fun snapshot(sessionId: UUID, snapshot: WireSnapshot): WireSnapshotReceipt {
        val payload = try { RunWireCodec.encode(snapshot) } catch (_: WireContractException) { BridgeJson.fail(BridgeFailure.INVALID_REQUEST) }
        val result = exchange("sessions/$sessionId/snapshot", "PUT", payload, setOf(200))
        return try { RunWireCodec.decodeSnapshotReceipt(result) } catch (_: WireContractException) { BridgeJson.fail() }
    }

    suspend fun events(sessionId: UUID, batch: WireEventBatch): WireEventReceipt {
        val payload = try { RunWireCodec.encode(batch) } catch (_: WireContractException) { BridgeJson.fail(BridgeFailure.INVALID_REQUEST) }
        val result = exchange("sessions/$sessionId/events", "POST", payload, setOf(200))
        return try { RunWireCodec.decodeEventReceipt(result) } catch (_: WireContractException) { BridgeJson.fail() }
    }

    private fun sameServer(id: UUID) {
        if (id != discovery.serverInstanceId) {
            close()
            throw BridgeClientException(BridgeFailure.SERVER_INSTANCE_CHANGED, RetryAction.REDISCOVER)
        }
    }

    private suspend fun exchange(path: String, method: String, body: String?, expected: Set<Int>, idempotency: String? = null): String {
        if (closed.get()) throw BridgeClientException(BridgeFailure.CLOSED)
        val bytes = body?.toByteArray(Charsets.UTF_8)
        if (bytes != null && bytes.size > MAX_BODY) BridgeJson.fail(BridgeFailure.INVALID_REQUEST)
        val request = HttpRequest.newBuilder(URI("http", null, "127.0.0.1", discovery.port, "/v1/$path", null, null))
            .timeout(timeout).header("Authorization", "Bearer ${token.value()}")
            .header("Accept", "application/json").header("Content-Type", "application/json; charset=utf-8")
            .method(method, bytes?.let(HttpRequest.BodyPublishers::ofByteArray) ?: HttpRequest.BodyPublishers.noBody())
            .apply { idempotency?.let { header("Idempotency-Key", it) } }.build()
        val response = withTimeoutOrNull(requestTimeoutMillis) { await(request) }
            ?: throw BridgeClientException(BridgeFailure.TIMEOUT, RetryAction.TRANSIENT)
        val status = response.statusCode()
        val headers = response.headers()
        val retryAfter = headers.firstValue("Retry-After").orElse(null)
        val text = try { BridgeJson.utf8(response.body()) }
            catch (_: BridgeClientException) { throw BridgeRetry.invalidResponse(status, retryAfter) }
        if (status == 204) {
            if (status !in expected || response.body().isNotEmpty()) BridgeJson.fail()
            return text
        }
        val contentTypes = headers.allValues("Content-Type")
        if (text.isNotEmpty() && (contentTypes.size != 1 || !jsonContentType(contentTypes.single()))) {
            throw BridgeRetry.invalidResponse(status, retryAfter)
        }
        if (status !in expected) {
            throw BridgeRetry.error(status, text, retryAfter)
        }
        return text
    }

    private suspend fun await(request: HttpRequest): HttpResponse<ByteArray> = suspendCancellableCoroutine { continuation ->
        val exceeded = AtomicBoolean(false)
        val handler = HttpResponse.BodyHandler<ByteArray> { info ->
            val limited = HttpResponse.BodyHandlers.limiting(HttpResponse.BodyHandlers.ofByteArray(), MAX_BODY.toLong()).apply(info)
            object : HttpResponse.BodySubscriber<ByteArray> by limited {
                private var received = 0L
                override fun onNext(items: List<ByteBuffer>) {
                    val count = items.sumOf { it.remaining().toLong() }
                    if (count > MAX_BODY - received) exceeded.set(true) else received += count
                    limited.onNext(items)
                }
            }
        }
        val future = try { http.sendAsync(request, handler) } catch (_: Exception) {
            continuation.resumeWithException(BridgeClientException(if (closed.get()) BridgeFailure.CLOSED else BridgeFailure.IO_FAILURE))
            return@suspendCancellableCoroutine
        }
        active.add(future)
        if (closed.get()) future.cancel(true)
        continuation.invokeOnCancellation { future.cancel(true) }
        future.whenComplete { response, error ->
            active.remove(future)
            if (continuation.isActive) {
                if (error == null) continuation.resume(response)
                else {
                    val cause = error.cause ?: error
                    val failure = when {
                        closed.get() -> BridgeFailure.CLOSED
                        exceeded.get() -> BridgeFailure.RESPONSE_TOO_LARGE
                        cause is java.net.http.HttpTimeoutException -> BridgeFailure.TIMEOUT
                        else -> BridgeFailure.IO_FAILURE
                    }
                    val retry = if (failure == BridgeFailure.TIMEOUT || failure == BridgeFailure.IO_FAILURE) RetryAction.TRANSIENT else RetryAction.STOP
                    continuation.resumeWithException(BridgeClientException(failure, retry))
                }
            }
        }
    }

    override fun close() {
        if (closed.compareAndSet(false, true)) {
            active.forEach { it.cancel(true) }
            http.shutdownNow()
            ownerHandle?.dispose()
        }
    }

    private fun jsonContentType(value: String): Boolean {
        val parts = value.split(';').map(String::trim)
        return parts[0].equals("application/json", ignoreCase = true) && parts.drop(1).all {
            it.equals("charset=utf-8", ignoreCase = true)
        }
    }
    companion object { private const val MAX_BODY = 65536 }
}

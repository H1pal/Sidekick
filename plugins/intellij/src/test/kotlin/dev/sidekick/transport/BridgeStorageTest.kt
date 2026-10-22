package dev.sidekick.transport

import kotlinx.coroutines.*
import org.junit.Assert.*
import org.junit.Test
import java.awt.EventQueue
import java.nio.file.Files
import java.nio.file.Path
import java.nio.file.attribute.PosixFilePermissions
import java.util.UUID

class BridgeStorageTest {
    private val id = UUID.fromString("90000000-0000-4000-8000-000000000001")
    private val json = """{"port":45678,"server_instance_id":"$id","protocol_version":1}"""

    @Test fun `secure discovery reads the exact three public fields`() = runBlocking<Unit> {
        directory { dir ->
            val file = discovery(dir, json)
            assertEquals(BridgeDiscovery(45678, id), BridgeDiscoveryReader.read(file))
            assertEquals(setOf("port", "server_instance_id", "protocol_version"), BridgeJson.root(Files.readString(file)).keySet())
        }
    }

    @Test fun `discovery rejects permissions symlinks and hardlinks`() = runBlocking<Unit> {
        directory { dir ->
            val file = discovery(dir, json)
            Files.setPosixFilePermissions(file, PosixFilePermissions.fromString("rw-r--r--"))
            invalid { BridgeDiscoveryReader.read(file) }
            Files.setPosixFilePermissions(file, PosixFilePermissions.fromString("rw-------"))
            Files.setPosixFilePermissions(dir, PosixFilePermissions.fromString("rwxr-x---"))
            invalid { BridgeDiscoveryReader.read(file) }
            Files.setPosixFilePermissions(dir, PosixFilePermissions.fromString("rwx------"))
            val link = dir.resolve("link.json")
            Files.createSymbolicLink(link, file)
            invalid { BridgeDiscoveryReader.read(link) }
            Files.delete(link)
            Files.createLink(link, file)
            invalid { BridgeDiscoveryReader.read(file) }
            Files.delete(link)
            assertEquals(45678, BridgeDiscoveryReader.read(file).port)
        }
    }

    @Test fun `discovery refuses directory leaves and symlink directory paths`() = runBlocking<Unit> {
        directory { dir ->
            invalid { BridgeDiscoveryReader.read(dir) }
            val file = discovery(dir, json)
            val alias = dir.resolveSibling("${dir.fileName}-alias")
            try {
                Files.createSymbolicLink(alias, dir)
                invalid { BridgeDiscoveryReader.read(alias.resolve(file.fileName)) }
            } finally { Files.deleteIfExists(alias) }
        }
    }

    @Test fun `discovery rejects oversized invalid UTF8 JSON coercion and extra secret fields`() = runBlocking<Unit> {
        directory { dir ->
            val bad = listOf("", "{", "{'port':1}", "{}", "[]", json.dropLast(1) + ",\"token\":\"secret\"}",
                json.replace("45678", "0"), json.replace("45678", "65536"), json.replace("45678", "\"45678\""),
                json.replace("45678", "true"), json.replace("45678", "1.5"), json.replace(id.toString(), "1-1-1-1-1"),
                json.replace("1}", "\"1\"}"), " ".repeat(4097) + json)
            for (source in bad) invalid { BridgeDiscoveryReader.read(discovery(dir, source)) }
            val file = discovery(dir, json)
            Files.write(file, byteArrayOf(0xc3.toByte(), 0x28))
            invalid { BridgeDiscoveryReader.read(file) }
            Files.delete(file)
            val missing = failure { BridgeDiscoveryReader.read(file) }
            assertEquals("DISCOVERY_UNAVAILABLE", missing.code.name)
            assertEquals(RetryAction.REDISCOVER, missing.retry)
            assertEquals(45678, BridgeDiscoveryReader.read(discovery(dir, json)).port)
        }
    }

    @Test fun `unknown discovery protocol is a distinct fixed error`() = runBlocking<Unit> {
        directory { dir ->
            val error = failure { BridgeDiscoveryReader.read(discovery(dir, json.replace("1}", "2}"))) }
            assertEquals(BridgeFailure.PROTOCOL_MISMATCH, error.code)
        }
    }

    @Test fun `token store isolates handles and performs blocking backend operations off EDT`() {
        val backend = FakeCredentials()
        val store = BridgeTokenStore(backend)
        val first = UUID.randomUUID()
        val second = UUID.randomUUID()
        val token = BridgeToken.parse("a".repeat(64))
        EventQueue.invokeAndWait {
            runBlocking {
                store.save(first, token)
                assertEquals(token.value(), store.load(first)?.value())
                assertNull(store.load(second))
                store.delete(first)
                assertNull(store.load(first))
            }
        }
        assertFalse(backend.onEdt)
        assertEquals(5, backend.calls)
        assertFalse(token.toString().contains(token.value()))
    }

    @Test fun `token validation and backend failures never expose credentials or original errors`() = runBlocking<Unit> {
        for (bad in listOf("", "a".repeat(63), "a".repeat(65), "A".repeat(64), "x".repeat(64), "a".repeat(63) + "\n")) {
            val error = assertThrows(BridgeClientException::class.java) { BridgeToken.parse(bad) }
            assertEquals(BridgeFailure.INVALID_TOKEN, error.code)
            assertNull(error.cause)
        }
        val backend = object : BridgeCredentialBackend {
            override fun load(handle: UUID): String? = error("secret-original-error")
            override fun store(handle: UUID, secret: String?) = error("secret-original-error")
        }
        val store = BridgeTokenStore(backend)
        val handle = UUID.randomUUID()
        for (action in listOf<suspend () -> Unit>({ store.load(handle); Unit }, { store.save(handle, BridgeToken.parse("a".repeat(64))) }, { store.delete(handle) })) {
            val error = failure { action() }
            assertEquals(BridgeFailure.CREDENTIALS_UNAVAILABLE, error.code)
            assertEquals("CREDENTIALS_UNAVAILABLE", error.message)
            assertNull(error.cause)
        }
    }

    @Test fun `discovery owner checks reject a different UID without changing real filesystem ownership`() {
        val values: Map<String, Any> = mapOf("uid" to 501, "mode" to 384, "nlink" to 1, "size" to 100,
            "isRegularFile" to true, "fileKey" to "identity")
        BridgeDiscoveryReader.validateMetadata(values, 501, false)
        val error = assertThrows(BridgeClientException::class.java) { BridgeDiscoveryReader.validateMetadata(values, 502, false) }
        assertEquals(BridgeFailure.INVALID_DISCOVERY, error.code)
    }

    @Test fun `PasswordSafe service names are isolated by UUID and require no credential lookup to construct`() {
        val adapter = PasswordSafeCredentialBackend { error("No real PasswordSafe access allowed in tests") }
        val first = UUID.randomUUID()
        val second = UUID.randomUUID()
        assertTrue(adapter.attributes(first).serviceName.contains("Sidekick"))
        assertTrue(adapter.attributes(first).serviceName.contains(first.toString()))
        assertNotEquals(adapter.attributes(first), adapter.attributes(second))
    }

    @Test fun `atomic public discovery replacement yields a valid endpoint or rediscovery only`() = runBlocking<Unit> {
        directory { dir ->
            val file = discovery(dir, json)
            val writing = java.util.concurrent.atomic.AtomicBoolean(true)
            val executor = java.util.concurrent.Executors.newSingleThreadExecutor()
            val writer = executor.submit {
                while (writing.get()) {
                    val replacement = Files.createTempFile(dir, "bridge-", ".json", PosixFilePermissions.asFileAttribute(PosixFilePermissions.fromString("rw-------")))
                    Files.writeString(replacement, json)
                    Files.move(replacement, file, java.nio.file.StandardCopyOption.ATOMIC_MOVE, java.nio.file.StandardCopyOption.REPLACE_EXISTING)
                }
            }
            try {
                repeat(80) {
                    try { assertEquals(45678, BridgeDiscoveryReader.read(file).port) }
                    catch (error: BridgeClientException) {
                        if (error.code != BridgeFailure.DISCOVERY_UNAVAILABLE) throw AssertionError("Unexpected atomic-read classification", error)
                        assertEquals(RetryAction.REDISCOVER, error.retry)
                    }
                }
            } finally {
                writing.set(false)
                writer.get(3, java.util.concurrent.TimeUnit.SECONDS)
                executor.shutdownNow()
            }
            assertEquals(45678, BridgeDiscoveryReader.read(file).port)
        }
    }

    @Test fun `PasswordSafe adapter refuses EDT calls before resolving the actual service`() {
        val adapter = PasswordSafeCredentialBackend { error("Actual service must not be accessed") }
        EventQueue.invokeAndWait {
            val error = assertThrows(BridgeClientException::class.java) { adapter.load(UUID.randomUUID()) }
            assertEquals(BridgeFailure.CREDENTIALS_UNAVAILABLE, error.code)
        }
    }

    @Test fun `credential backend cancellation is preserved`() = runBlocking<Unit> {
        val backend = object : BridgeCredentialBackend {
            override fun load(handle: UUID): String? = throw CancellationException()
            override fun store(handle: UUID, secret: String?) = throw com.intellij.openapi.progress.ProcessCanceledException()
        }
        val store = BridgeTokenStore(backend)
        assertTrue(runCatching { store.load(UUID.randomUUID()) }.exceptionOrNull() is CancellationException)
        assertTrue(runCatching { store.delete(UUID.randomUUID()) }.exceptionOrNull() is com.intellij.openapi.progress.ProcessCanceledException)
    }

    @Test fun `credential backend control flow marker is preserved`() = runBlocking<Unit> {
        class ControlFlow : RuntimeException(), com.intellij.openapi.diagnostic.ControlFlowException
        val signal = ControlFlow()
        val backend = object : BridgeCredentialBackend {
            override fun load(handle: UUID): String? = throw signal
            override fun store(handle: UUID, secret: String?) = throw signal
        }
        val store = BridgeTokenStore(backend)
        for (error in listOf(runCatching { store.load(UUID.randomUUID()) }.exceptionOrNull(),
            runCatching { store.delete(UUID.randomUUID()) }.exceptionOrNull())) {
            // Coroutine stack-trace recovery may copy an exception around its original cause.
            assertTrue(error is ControlFlow)
            assertTrue(generateSequence(error) { it.cause }.any { it === signal })
        }
    }

    @Test fun `unlinked secure metadata is rediscovered while multiple hard links remain unsafe`() {
        val values: Map<String, Any> = mapOf("uid" to 501, "mode" to 384, "nlink" to 0, "size" to 100,
            "isRegularFile" to true, "fileKey" to "identity")
        val raced = assertThrows(BridgeClientException::class.java) { BridgeDiscoveryReader.validateMetadata(values, 501, false) }
        assertEquals(BridgeFailure.DISCOVERY_UNAVAILABLE, raced.code)
        assertEquals(RetryAction.REDISCOVER, raced.retry)
        val hardlinked = assertThrows(BridgeClientException::class.java) { BridgeDiscoveryReader.validateMetadata(values + ("nlink" to 2), 501, false) }
        assertEquals(BridgeFailure.INVALID_DISCOVERY, hardlinked.code)
        assertEquals(RetryAction.STOP, hardlinked.retry)
    }

    private class FakeCredentials : BridgeCredentialBackend {
        val values = mutableMapOf<UUID, String>()
        var onEdt = false
        var calls = 0
        override fun load(handle: UUID): String? { onEdt = onEdt || EventQueue.isDispatchThread(); calls++; return values[handle] }
        override fun store(handle: UUID, secret: String?) {
            onEdt = onEdt || EventQueue.isDispatchThread(); calls++
            if (secret == null) values.remove(handle) else values[handle] = secret
        }
    }
    private suspend fun directory(block: suspend (Path) -> Unit) {
        val dir = Files.createTempDirectory("sidekick-discovery-").toRealPath()
        Files.setPosixFilePermissions(dir, PosixFilePermissions.fromString("rwx------"))
        try { block(dir) } finally { Files.walk(dir).use { paths -> paths.sorted(Comparator.reverseOrder()).forEach { Files.deleteIfExists(it) } } }
    }
    private fun discovery(dir: Path, contents: String): Path = dir.resolve("bridge.json").also {
        Files.writeString(it, contents)
        Files.setPosixFilePermissions(it, PosixFilePermissions.fromString("rw-------"))
    }
    private suspend fun invalid(action: suspend () -> Any) { assertEquals(BridgeFailure.INVALID_DISCOVERY, failure(action).code) }
    private suspend fun failure(action: suspend () -> Any): BridgeClientException {
        try { action(); fail("Expected failure") } catch (error: BridgeClientException) {
            assertNull(error.cause); assertEquals(error.code.name, error.message); return error
        }
        error("unreachable")
    }
}

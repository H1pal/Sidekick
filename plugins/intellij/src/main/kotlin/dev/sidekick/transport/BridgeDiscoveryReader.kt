package dev.sidekick.transport

import com.sun.security.auth.module.UnixSystem
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.nio.ByteBuffer
import java.nio.file.Files
import java.nio.file.LinkOption.NOFOLLOW_LINKS
import java.nio.file.OpenOption
import java.nio.file.Path
import java.nio.file.StandardOpenOption.READ

/** Reads public endpoint metadata only. Tokens are never part of this file. */
object BridgeDiscoveryReader {
    suspend fun read(file: Path): BridgeDiscovery = withContext(Dispatchers.IO) {
        try {
            if (!file.fileSystem.supportedFileAttributeViews().containsAll(setOf("unix", "posix"))) {
                BridgeJson.fail(BridgeFailure.UNSUPPORTED_PLATFORM)
            }
            val uid = UnixSystem().uid
            val path = file.toAbsolutePath().normalize()
            val directory = path.parent ?: invalid()
            // Check links before resolving: even a dangling directory link is unsafe, not unavailable.
            var ancestor: Path? = directory
            while (ancestor != null) {
                if (Files.isSymbolicLink(ancestor)) invalid()
                ancestor = ancestor.parent
            }
            if (directory.toRealPath() != directory) invalid()
            val dirBefore = metadata(directory)
            val before = metadata(path)
            validateMetadata(dirBefore, uid, directory = true)
            validateMetadata(before, uid, directory = false)
            val buffer = ByteBuffer.allocate(4097)
            Files.newByteChannel(path, setOf<OpenOption>(READ, NOFOLLOW_LINKS)).use { channel ->
                while (buffer.hasRemaining()) {
                    if (channel.read(buffer) == -1) break
                }
            }
            if (buffer.position() > 4096) invalid()
            val after = metadata(path)
            val dirAfter = metadata(directory)
            validateMetadata(after, uid, directory = false)
            validateMetadata(dirAfter, uid, directory = true)
            if (before != after || dirBefore != dirAfter) unavailable()
            val root = BridgeJson.root(BridgeJson.utf8(buffer.array().copyOf(buffer.position()), BridgeFailure.INVALID_DISCOVERY), BridgeFailure.INVALID_DISCOVERY)
            if (root.keySet() != setOf("port", "server_instance_id", "protocol_version")) invalid()
            val port = BridgeJson.integer(BridgeJson.required(root, "port"))
            if (port !in 1..65535) invalid()
            val protocol = BridgeJson.integer(BridgeJson.required(root, "protocol_version"))
            if (protocol != 1L) BridgeJson.fail(BridgeFailure.PROTOCOL_MISMATCH)
            BridgeDiscovery(port.toInt(), BridgeJson.uuid(BridgeJson.required(root, "server_instance_id")))
        } catch (error: BridgeClientException) {
            if (error.code in setOf(BridgeFailure.PROTOCOL_MISMATCH, BridgeFailure.UNSUPPORTED_PLATFORM, BridgeFailure.DISCOVERY_UNAVAILABLE, BridgeFailure.INVALID_DISCOVERY)) throw error
            invalid()
        } catch (_: UnsupportedOperationException) { BridgeJson.fail(BridgeFailure.UNSUPPORTED_PLATFORM) }
        catch (_: UnsatisfiedLinkError) { BridgeJson.fail(BridgeFailure.UNSUPPORTED_PLATFORM) }
        catch (_: java.nio.file.NoSuchFileException) { unavailable() }
        catch (_: java.io.IOException) { invalid() }
        catch (_: SecurityException) { invalid() }
    }

    private fun metadata(path: Path): Map<String, Any> = Files.readAttributes(
        path, "unix:uid,mode,nlink,isRegularFile,isDirectory,fileKey,size,lastModifiedTime", NOFOLLOW_LINKS
    )

    internal fun validateMetadata(values: Map<String, Any>, expectedUid: Long, directory: Boolean) {
        if ((values["uid"] as? Number)?.toLong() != expectedUid) invalid()
        val mode = (values["mode"] as? Number)?.toInt() ?: invalid()
        if (mode and 4095 != if (directory) 448 else 384) invalid() // 0700 / 0600 including special bits
        if (values[if (directory) "isDirectory" else "isRegularFile"] != true || values["fileKey"] == null) invalid()
        if (!directory) {
            val size = (values["size"] as? Number)?.toLong() ?: invalid()
            val links = (values["nlink"] as? Number)?.toLong() ?: invalid()
            // A vnode being atomically replaced can be observed after its last link is removed.
            if (links == 0L) unavailable()
            if (links != 1L || size !in 0L..4096L) invalid()
        }
    }

    private fun unavailable(): Nothing = throw BridgeClientException(BridgeFailure.DISCOVERY_UNAVAILABLE, RetryAction.REDISCOVER)
    private fun invalid(): Nothing = BridgeJson.fail(BridgeFailure.INVALID_DISCOVERY)
}

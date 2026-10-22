import Darwin
import Foundation

/// Descriptor-relative operations keep a replaced or symlinked pathname from redirecting writes.
struct EndpointDiscovery: Sendable {
  let directory: URL

  func publish(_ endpoint: BridgeEndpoint) throws {
    let fd = try openDirectory(create: true)
    defer { close(fd) }
    try withLock(fd) {
      try rejectUnsafeFile(in: fd)
      let name = ".bridge-\(UUID().uuidString).tmp"
      let temporary = openat(fd, name, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
      guard temporary >= 0 else { throw BridgeError.unsafeDiscovery }
      defer {
        close(temporary)
        unlinkat(fd, name, 0)
      }
      guard fchmod(temporary, 0o600) == 0 else { throw BridgeError.unsafeDiscovery }
      let data = try JSONEncoder().encode(endpoint)
      try data.withUnsafeBytes { bytes in
        var offset = 0
        while offset < bytes.count {
          let written = write(
            temporary, bytes.baseAddress!.advanced(by: offset), bytes.count - offset)
          guard written > 0 else { throw BridgeError.unsafeDiscovery }
          offset += written
        }
      }
      guard fsync(temporary) == 0 else { throw BridgeError.unsafeDiscovery }
      try rejectUnsafeFile(in: fd)
      guard renameat(fd, name, fd, "bridge.json") == 0 else { throw BridgeError.unsafeDiscovery }
    }
  }

  func remove(ifOwnedBy serverInstanceID: UUID) throws {
    let fd = try openDirectory(create: false)
    defer { close(fd) }
    try withLock(fd) {
      try rejectUnsafeFile(in: fd)
      let file = openat(fd, "bridge.json", O_RDONLY | O_NOFOLLOW | O_CLOEXEC)
      if file < 0 {
        if errno == ENOENT { return }
        throw BridgeError.unsafeDiscovery
      }
      defer { close(file) }
      var info = stat()
      guard fstat(file, &info) == 0, info.st_size <= 4096 else { throw BridgeError.unsafeDiscovery }
      var bytes = [UInt8](repeating: 0, count: Int(info.st_size))
      let count = read(file, &bytes, bytes.count)
      guard count == bytes.count else { throw BridgeError.unsafeDiscovery }
      guard let endpoint = try? JSONDecoder().decode(BridgeEndpoint.self, from: Data(bytes)),
        endpoint.serverInstanceID == serverInstanceID
      else { return }
      guard unlinkat(fd, "bridge.json", 0) == 0 else { throw BridgeError.unsafeDiscovery }
    }
  }

  private func openDirectory(create: Bool) throws -> Int32 {
    let components = directory.pathComponents.dropFirst()
    guard !components.isEmpty, !components.contains(".."), !components.contains(".") else {
      throw BridgeError.unsafeDiscovery
    }
    var fd = open("/", O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
    guard fd >= 0 else { throw BridgeError.unsafeDiscovery }
    do {
      for (index, component) in components.enumerated() {
        if create && index == components.count - 1 {
          if mkdirat(fd, component, 0o700) != 0 && errno != EEXIST {
            throw BridgeError.unsafeDiscovery
          }
        }
        let child = openat(fd, component, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard child >= 0 else { throw BridgeError.unsafeDiscovery }
        close(fd)
        fd = child
      }
      var info = stat()
      guard fstat(fd, &info) == 0, info.st_uid == getuid(), fchmod(fd, 0o700) == 0 else {
        throw BridgeError.unsafeDiscovery
      }
      return fd
    } catch {
      close(fd)
      throw error
    }
  }

  private func rejectUnsafeFile(in directoryFD: Int32) throws {
    var info = stat()
    if fstatat(directoryFD, "bridge.json", &info, AT_SYMLINK_NOFOLLOW) == 0 {
      guard info.st_mode & S_IFMT == S_IFREG, info.st_uid == getuid(), info.st_nlink == 1 else {
        throw BridgeError.unsafeDiscovery
      }
    } else if errno != ENOENT {
      throw BridgeError.unsafeDiscovery
    }
  }

  /// flock on the directory serializes publication and ownership-checked removal across instances.
  private func withLock<T>(_ fd: Int32, operation: () throws -> T) throws -> T {
    guard flock(fd, LOCK_EX) == 0 else { throw BridgeError.unsafeDiscovery }
    defer { flock(fd, LOCK_UN) }
    return try operation()
  }
}

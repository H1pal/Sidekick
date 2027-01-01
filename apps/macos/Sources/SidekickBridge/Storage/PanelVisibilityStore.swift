import Darwin
import Foundation
import SystemSQLite3

/// Uses the product database and writer lock shared by schema v1.
public actor PanelVisibilityStore {
  enum StorageError: Error {
    case unsafeLocation, unsupportedSchema, corrupted, unavailable
  }

  private let directory: URL

  public init(applicationSupportDirectory: URL) {
    directory = applicationSupportDirectory.appendingPathComponent("State", isDirectory: true)
  }

  public func loadHidden() throws -> Bool {
    try access(hidden: nil)
  }

  public func saveHidden(_ hidden: Bool) throws {
    _ = try access(hidden: hidden)
  }

  private func access(hidden: Bool?) throws -> Bool {
    let directoryFD = try privateDirectory()
    defer { close(directoryFD) }
    let lock = try openFile("writer.lock", in: directoryFD, flags: O_CREAT | O_RDWR)
    defer { close(lock) }
    guard flock(lock, LOCK_EX | LOCK_NB) == 0 else { throw StorageError.unavailable }

    for name in ["state.sqlite3-journal", "state.sqlite3-wal", "state.sqlite3-shm"] {
      let sidecar = try openFile(name, in: directoryFD, flags: O_RDONLY, optional: true)
      if sidecar >= 0 { close(sidecar) }
    }
    let file = try openFile("state.sqlite3", in: directoryFD, flags: O_CREAT | O_RDWR)
    close(file)
    var database: OpaquePointer?
    defer { sqlite3_close_v2(database) }
    try check(
      sqlite3_open_v2(
        directory.appendingPathComponent("state.sqlite3").path, &database,
        SQLITE_OPEN_READWRITE | SQLITE_OPEN_NOFOLLOW, nil))
    guard let database else { throw StorageError.unavailable }
    try check(sqlite3_busy_timeout(database, 250))
    try query(database, "PRAGMA trusted_schema = OFF")
    guard try query(database, "PRAGMA journal_mode") == "delete" else {
      throw StorageError.unsupportedSchema
    }
    try query(database, "PRAGMA synchronous = EXTRA")
    try query(database, "BEGIN IMMEDIATE")
    do {
      let version = try query(database, "PRAGMA user_version")
      let application = try query(database, "PRAGMA application_id")
      guard try query(database, "PRAGMA integrity_check") == "ok" else {
        throw StorageError.corrupted
      }
      if version == "0", application == "0",
        try query(database, "SELECT count(*) FROM sqlite_schema") == "0"
      {
        try query(database, Self.schema)
      } else if version != "1" || application != "1397441355" {
        throw StorageError.unsupportedSchema
      }
      guard
        try query(
          database,
          "SELECT sql FROM sqlite_schema WHERE type = 'table' AND name = 'metadata'"
        ) == "CREATE TABLE metadata (key TEXT PRIMARY KEY, value BLOB NOT NULL)",
        try query(
          database,
          "SELECT count(*) FROM sqlite_schema WHERE type = 'trigger' AND tbl_name = 'metadata'"
        ) == "0"
      else { throw StorageError.corrupted }

      let stored = try query(
        database,
        """
        SELECT CASE
          WHEN typeof(value) != 'blob' OR NOT json_valid(CAST(value AS TEXT)) THEN 'invalid'
          WHEN json_type(CAST(value AS TEXT)) != 'object' THEN 'invalid'
          ELSE coalesce(json_type(CAST(value AS TEXT), '$.hidden'), 'invalid')
        END FROM metadata WHERE key = 'preferences'
        """)
      guard stored == nil || stored == "true" || stored == "false" else {
        throw StorageError.corrupted
      }
      if let hidden {
        let boolean = hidden ? "true" : "false"
        try query(
          database,
          """
          INSERT INTO metadata VALUES ('preferences',
            CAST(json_set('{"acknowledgedFailures":[]}', '$.hidden', json('\(boolean)')) AS BLOB))
          ON CONFLICT(key) DO UPDATE SET value =
            CAST(json_set(CAST(value AS TEXT), '$.hidden', json('\(boolean)')) AS BLOB)
          """)
      }
      try query(database, "COMMIT")
      return hidden ?? (stored == "true")
    } catch {
      _ = try? query(database, "ROLLBACK")
      throw error
    }
  }

  // Match the existing v1 schema so the later session repository can open this database.
  private static let schema = """
    CREATE TABLE metadata (key TEXT PRIMARY KEY, value BLOB NOT NULL);
    CREATE TABLE session_lifetimes (id TEXT PRIMARY KEY, expired_at REAL);
    CREATE TABLE ledger (session_id TEXT NOT NULL, kind TEXT NOT NULL, id TEXT NOT NULL,
      identity BLOB NOT NULL, receipt BLOB, PRIMARY KEY(session_id, kind, id));
    CREATE TABLE registrations (connector_id TEXT NOT NULL, key TEXT NOT NULL, session_id TEXT NOT NULL,
      identity BLOB NOT NULL, response BLOB NOT NULL, PRIMARY KEY(connector_id, key));
    CREATE TABLE run_cursors (id TEXT PRIMARY KEY, connector_id TEXT NOT NULL, project_id TEXT NOT NULL,
      session_id TEXT NOT NULL, sequence INTEGER NOT NULL, status TEXT NOT NULL, terminal_at REAL,
      visible_until REAL, terminal_order INTEGER);
    CREATE INDEX run_history ON run_cursors(project_id, terminal_order DESC);
    CREATE TABLE connections (id TEXT PRIMARY KEY, created_at REAL NOT NULL, revoked_at REAL);
    PRAGMA application_id = 1397441355;
    PRAGMA user_version = 1;
    """

  // A private, owned leaf beneath nonsymlinked, trusted ancestors keeps SQLite's pathname stable.
  private func privateDirectory() throws -> Int32 {
    let components = directory.pathComponents.dropFirst()
    guard directory.isFileURL, directory.path.hasPrefix("/"), !components.isEmpty,
      !components.contains(".."), !components.contains(".")
    else { throw StorageError.unsafeLocation }
    var fd = open("/", O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
    guard fd >= 0 else { throw StorageError.unsafeLocation }
    do {
      for (index, component) in components.enumerated() {
        let flags = O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC
        var child = openat(fd, component, flags)
        if child < 0 && errno == ENOENT {
          guard mkdirat(fd, component, 0o700) == 0 || errno == EEXIST else {
            throw StorageError.unsafeLocation
          }
          child = openat(fd, component, flags)
        }
        guard child >= 0 else { throw StorageError.unsafeLocation }
        close(fd)
        fd = child
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_uid == 0 || info.st_uid == getuid(),
          info.st_mode & 0o022 == 0 || (info.st_uid == 0 && info.st_mode & S_ISVTX != 0)
        else { throw StorageError.unsafeLocation }
        if index == components.count - 1,
          info.st_uid != getuid() || info.st_mode & 0o777 != 0o700
        {
          throw StorageError.unsafeLocation
        }
      }
      return fd
    } catch {
      close(fd)
      throw error
    }
  }

  private func openFile(
    _ name: String, in directory: Int32, flags: Int32, optional: Bool = false
  ) throws -> Int32 {
    let fd = openat(directory, name, flags | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK, 0o600)
    if fd < 0, optional, errno == ENOENT { return -1 }
    guard fd >= 0 else { throw StorageError.unsafeLocation }
    var info = stat()
    guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
      info.st_uid == getuid(), info.st_nlink == 1, info.st_mode & 0o777 == 0o600
    else {
      close(fd)
      throw StorageError.unsafeLocation
    }
    return fd
  }

  @discardableResult
  private func query(_ database: OpaquePointer, _ sql: String) throws -> String? {
    var value: String?
    let code = withUnsafeMutablePointer(to: &value) { result in
      sqlite3_exec(
        database, sql,
        { context, _, columns, _ in
          if let context, let column = columns?.pointee {
            context.assumingMemoryBound(to: String?.self).pointee = String(cString: column)
          }
          return 0
        }, result, nil)
    }
    try check(code)
    return value
  }

  private func check(_ code: Int32) throws {
    switch code & 0xff {
    case SQLITE_OK: return
    case SQLITE_CORRUPT, SQLITE_NOTADB: throw StorageError.corrupted
    default: throw StorageError.unavailable
    }
  }
}

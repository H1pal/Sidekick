import Foundation
import SystemSQLite3
import Testing

@testable import SidekickBridge

struct PanelVisibilityStoreTests {
  @Test func newStoreShowsPanelAndBothChoicesSurviveReopening() async throws {
    let root = try temporaryRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    func store() -> PanelVisibilityStore { .init(applicationSupportDirectory: root) }

    #expect(try await store().loadHidden() == false)
    try await store().saveHidden(true)
    #expect(try await store().loadHidden())
    try await store().saveHidden(false)
    #expect(try await store().loadHidden() == false)
  }

  @Test func v1PreferencesPreserveOtherFieldsAndRejectBadValues() async throws {
    let root = try temporaryRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let store = PanelVisibilityStore(applicationSupportDirectory: root)
    try await store.saveHidden(true)
    try edit(
      root,
      """
      UPDATE metadata SET value = CAST(
        '{"hidden":true,"panelX":42,"acknowledgedFailures":[],"future":{"mode":3}}' AS BLOB);
      """)
    try await store.saveHidden(false)
    try edit(
      root,
      """
      CREATE TEMP TABLE expectation (value INTEGER CHECK (value IS 1));
      INSERT INTO expectation SELECT json_extract(CAST(value AS TEXT), '$.panelX') = 42
        AND json_extract(CAST(value AS TEXT), '$.future.mode') = 3
        AND json_type(CAST(value AS TEXT), '$.hidden') = 'false'
        AND json_type(CAST(value AS TEXT), '$.acknowledgedFailures') = 'array'
        FROM metadata WHERE key = 'preferences';
      """)
    try edit(root, #"UPDATE metadata SET value = CAST('{"hidden":0}' AS BLOB)"#)
    let bytes = try Data(contentsOf: database(root))
    await #expect(throws: PanelVisibilityStore.StorageError.corrupted) {
      try await store.saveHidden(true)
    }
    #expect(try Data(contentsOf: database(root)) == bytes)
  }

  @Test func refusedSchemaAndUnsafeAncestorLeaveDatabaseIntact() async throws {
    let root = try temporaryRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let store = PanelVisibilityStore(applicationSupportDirectory: root)
    try await store.saveHidden(true)
    try edit(root, "PRAGMA user_version = 2")
    let bytes = try Data(contentsOf: database(root))
    await #expect(throws: PanelVisibilityStore.StorageError.unsupportedSchema) {
      _ = try await store.loadHidden()
    }
    let alias = root.appendingPathComponent("alias")
    try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: root)
    let unsafe = PanelVisibilityStore(applicationSupportDirectory: alias)
    await #expect(throws: PanelVisibilityStore.StorageError.unsafeLocation) {
      try await unsafe.saveHidden(false)
    }
    #expect(try Data(contentsOf: database(root)) == bytes)
  }

  @Test func failedCommitRollsBackVisibility() async throws {
    let root = try temporaryRoot()
    defer { try? FileManager.default.removeItem(at: root) }
    let store = PanelVisibilityStore(applicationSupportDirectory: root)
    try await store.saveHidden(true)
    let reader = try openDatabase(root)
    defer { sqlite3_close(reader) }
    // A reader permits BEGIN IMMEDIATE and UPDATE but denies the writer's COMMIT.
    try execute(reader, "BEGIN; SELECT value FROM metadata;")
    await #expect(throws: PanelVisibilityStore.StorageError.unavailable) {
      try await store.saveHidden(false)
    }
    try execute(reader, "ROLLBACK")
    #expect(try await store.loadHidden())
  }

  private func temporaryRoot() throws -> URL {
    let root = URL(fileURLWithPath: "/private/tmp").appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(
      at: root, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
    return root
  }

  private func database(_ root: URL) -> URL { root.appendingPathComponent("State/state.sqlite3") }

  private func openDatabase(_ root: URL) throws -> OpaquePointer {
    var db: OpaquePointer?
    let result = sqlite3_open_v2(database(root).path, &db, SQLITE_OPEN_READWRITE, nil)
    if result != SQLITE_OK { sqlite3_close(db) }
    try #require(result == SQLITE_OK)
    return try #require(db)
  }

  private func edit(_ root: URL, _ sql: String) throws {
    let db = try openDatabase(root)
    defer { sqlite3_close(db) }
    try execute(db, sql)
  }

  private func execute(_ db: OpaquePointer, _ sql: String) throws {
    try #require(sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK)
  }
}

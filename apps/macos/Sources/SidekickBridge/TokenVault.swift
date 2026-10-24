import CryptoKit
import Foundation
import LocalAuthentication
import Security

/// Vault implementations do not offer a token export operation.
public protocol TokenVault: Sendable {
  func insert(token: Data, connectorID: UUID) async throws
  func authenticate(token: Data) async throws -> UUID?
  func revoke(connectorID: UUID) async throws
  func connections() async throws -> [ConnectionMetadata]
}

public actor InMemoryTokenVault: TokenVault {
  private var tokens: [UUID: Data] = [:]
  private var createdAt: [UUID: Date] = [:]
  public init() {}
  public func insert(token: Data, connectorID: UUID) {
    tokens[connectorID] = token
    createdAt[connectorID] = Date()
  }
  public func authenticate(token: Data) -> UUID? {
    guard !token.isEmpty else { return nil }
    return tokens.first { constantTimeEqual($0.value, token) }?.key
  }
  public func revoke(connectorID: UUID) {
    tokens.removeValue(forKey: connectorID)
    createdAt.removeValue(forKey: connectorID)
  }
  public func connections() -> [ConnectionMetadata] {
    createdAt.map { ConnectionMetadata(connectorID: $0.key, createdAt: $0.value) }
      .sorted { $0.connectorID.uuidString < $1.connectorID.uuidString }
  }
}

/// All Security framework calls run on this actor, away from the main actor.
public actor KeychainTokenVault: TokenVault {
  private let service: String
  public init(service: String = "com.sidekick.bridge.connections") { self.service = service }

  public func insert(token: Data, connectorID: UUID) throws {
    var query = baseQuery
    query[kSecAttrAccount] = connectorID.uuidString
    query[kSecAttrGeneric] = Data(SHA256.hash(data: token))
    query[kSecValueData] = token
    query[kSecAttrSynchronizable] = false
    try check(SecItemAdd(query as CFDictionary, nil), operation: "insert")
  }

  public func authenticate(token: Data) throws -> UUID? {
    guard !token.isEmpty else { return nil }
    var query = baseQuery
    let context = LAContext()
    context.interactionNotAllowed = true
    query[kSecUseAuthenticationContext] = context
    query[kSecReturnAttributes] = true
    query[kSecReturnData] = true
    // macOS login Keychain rejects match-all combined with secret data (-50).
    // Search a one-way token digest, then compare the returned secret in constant time.
    query[kSecAttrGeneric] = Data(SHA256.hash(data: token))
    query[kSecMatchLimit] = kSecMatchLimitOne
    var result: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &result)
    if status == errSecItemNotFound { return nil }
    try check(status, operation: "authenticate")
    if let item = result as? [CFString: Any],
      let stored = item[kSecValueData] as? Data,
      constantTimeEqual(stored, token),
      let account = item[kSecAttrAccount] as? String
    {
      return UUID(uuidString: account)
    }
    return nil
  }

  public func revoke(connectorID: UUID) throws {
    var query = baseQuery
    query[kSecAttrAccount] = connectorID.uuidString
    let status = SecItemDelete(query as CFDictionary)
    if status != errSecItemNotFound { try check(status, operation: "revoke") }
  }

  public func connections() throws -> [ConnectionMetadata] {
    var query = baseQuery
    let context = LAContext()
    context.interactionNotAllowed = true
    query[kSecUseAuthenticationContext] = context
    query[kSecReturnAttributes] = true
    query[kSecMatchLimit] = kSecMatchLimitAll
    // Deliberately omit kSecReturnData: listing never fetches a secret.
    var result: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &result)
    if status == errSecItemNotFound { return [] }
    try check(status, operation: "connections")
    return (result as? [[CFString: Any]] ?? []).compactMap { item in
      guard let account = item[kSecAttrAccount] as? String,
        let id = UUID(uuidString: account), let date = item[kSecAttrCreationDate] as? Date
      else { return nil }
      return ConnectionMetadata(connectorID: id, createdAt: date)
    }.sorted { $0.connectorID.uuidString < $1.connectorID.uuidString }
  }

  private var baseQuery: [CFString: Any] {
    [kSecClass: kSecClassGenericPassword, kSecAttrService: service]
  }
  private func check(_ status: OSStatus, operation: String) throws {
    guard status == errSecSuccess else { throw VaultError.security(status, operation: operation) }
  }
}

enum VaultError: Error { case security(OSStatus, operation: String) }

private func constantTimeEqual(_ lhs: Data, _ rhs: Data) -> Bool {
  guard lhs.count == rhs.count else { return false }
  var difference: UInt8 = 0
  for (a, b) in zip(lhs, rhs) { difference |= a ^ b }
  return difference == 0
}

import Foundation
import Security

struct TokenBucket {
  private struct Balance {
    var tokens: Double
    var updated: TimeInterval
  }
  private var balances: [UUID: Balance] = [:]
  mutating func admit(connectorID: UUID, now: TimeInterval) -> Bool {
    var balance = balances[connectorID] ?? Balance(tokens: 40, updated: now)
    balance.tokens = min(40, balance.tokens + max(0, now - balance.updated) * 20)
    balance.updated = max(balance.updated, now)
    let allowed = balance.tokens + 0.000_000_001 >= 1
    if allowed { balance.tokens = max(0, balance.tokens - 1) }
    balances[connectorID] = balance
    return allowed
  }
  mutating func remove(connectorID: UUID) { balances.removeValue(forKey: connectorID) }
}

enum Admission: Sendable {
  case allowed(UUID)
  case unauthorized, limited, unavailable
}

actor RequestAdmission {
  let vault: any TokenVault
  private let now: @Sendable () -> TimeInterval
  private var bucket = TokenBucket()
  private var revoked: Set<UUID> = []
  init(vault: any TokenVault, now: @escaping @Sendable () -> TimeInterval) {
    self.vault = vault
    self.now = now
  }
  func createConnection() async throws -> ConnectionCredential {
    var bytes = [UInt8](repeating: 0, count: 32)
    guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else {
      throw BridgeError.randomGeneration
    }
    let token = bytes.map { String(format: "%02x", $0) }.joined()
    let id = UUID()
    try await vault.insert(token: Data(token.utf8), connectorID: id)
    return ConnectionCredential(connectorID: id, token: token)
  }
  func connections() async throws -> [ConnectionMetadata] {
    try await vault.connections().filter { !revoked.contains($0.connectorID) }
  }
  func revokeConnection(_ id: UUID) async throws {
    // Mark before awaiting the vault so a lookup already in flight cannot revive this connection.
    revoked.insert(id)
    try await vault.revoke(connectorID: id)
    bucket.remove(connectorID: id)
  }
  func admit(authorization: String?) async -> Admission {
    guard let authorization, authorization.hasPrefix("Bearer ") else { return .unauthorized }
    let token = String(authorization.dropFirst(7))
    guard token.utf8.count == 64,
      token.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) })
    else { return .unauthorized }
    do {
      guard let id = try await vault.authenticate(token: Data(token.utf8)), !revoked.contains(id)
      else { return .unauthorized }
      return bucket.admit(connectorID: id, now: now()) ? .allowed(id) : .limited
    } catch { return .unavailable }
  }
}

import Foundation
import Testing

@testable import SidekickBridge

struct TokenVaultTests {
  @Test func storedCredentialAuthenticatesAndRevokes() async throws {
    let vault = InMemoryTokenVault()
    let id = UUID()
    let token = Data(repeating: 37, count: 32)
    await vault.insert(token: token, connectorID: id)
    #expect(await vault.authenticate(token: token) == id)
    #expect(await vault.authenticate(token: Data()) == nil)
    await vault.revoke(connectorID: id)
    #expect(await vault.authenticate(token: token) == nil)
  }
}

extension TokenVaultTests {
  @Test func keychainUsesAnIsolatedServiceAndRevokesOnlyItsOwnFakeCredential() async throws {
    // Only synthetic data under this freshly generated service is ever queried or deleted.
    let vault = KeychainTokenVault(service: "com.sidekick.tests.\(UUID().uuidString)")
    let id = UUID()
    let token = Data(repeating: 93, count: 32)
    try await vault.insert(token: token, connectorID: id)
    do {
      #expect(try await vault.authenticate(token: token) == id)
      #expect(try await vault.authenticate(token: Data(repeating: 94, count: 32)) == nil)
    } catch {
      try? await vault.revoke(connectorID: id)
      throw error
    }
    try await vault.revoke(connectorID: id)
    #expect(try await vault.authenticate(token: token) == nil)
  }
}

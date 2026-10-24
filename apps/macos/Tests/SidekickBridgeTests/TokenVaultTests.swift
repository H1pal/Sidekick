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

extension TokenVaultTests {
  @Test func connectionListContainsOnlyMetadataAndTracksRevocation() async throws {
    let vault = InMemoryTokenVault()
    let id = UUID()
    await vault.insert(token: Data("synthetic-secret".utf8), connectorID: id)
    let metadata = await vault.connections()
    #expect(metadata.map(\.connectorID) == [id])
    #expect(!String(reflecting: metadata).contains("synthetic-secret"))
    await vault.revoke(connectorID: id)
    #expect(await vault.connections().isEmpty)
  }
}

extension TokenVaultTests {
  @Test func isolatedKeychainListsOnlyIDAndCreationDate() async throws {
    let vault = KeychainTokenVault(service: "com.sidekick.metadata-tests.\(UUID().uuidString)")
    let id = UUID()
    let other = UUID()
    let token = Data("synthetic-metadata-test-only".utf8)
    let before = Date().addingTimeInterval(-2)
    try await vault.insert(token: token, connectorID: id)
    try await vault.insert(token: Data("second-synthetic".utf8), connectorID: other)
    do {
      let items = try await vault.connections()
      #expect(Set(items.map(\.connectorID)) == [id, other])
      #expect(items.allSatisfy { $0.createdAt >= before && $0.createdAt <= Date() })
      #expect(!String(reflecting: items).contains("synthetic-metadata"))
      try await vault.revoke(connectorID: id)
      #expect(try await vault.connections().map(\.connectorID) == [other])
    } catch {
      try? await vault.revoke(connectorID: id)
      try? await vault.revoke(connectorID: other)
      throw error
    }
    try await vault.revoke(connectorID: other)
  }
  @Test func newCredentialDescriptionsAndReflectionRedactTheToken() {
    let value = ConnectionCredential(connectorID: UUID(), token: "synthetic-description-secret")
    #expect(!String(describing: value).contains(value.token))
    #expect(!String(reflecting: value).contains(value.token))
    var dump = ""
    Swift.dump(value, to: &dump)
    #expect(!dump.contains(value.token))
  }
}

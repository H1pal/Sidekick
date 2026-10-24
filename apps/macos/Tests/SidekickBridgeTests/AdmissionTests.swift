import Foundation
import Testing

@testable import SidekickBridge

struct AdmissionTests {
  @Test func fortyRequestBurstRefillsAtTwentyPerSecondPerConnection() {
    var bucket = TokenBucket()
    let first = UUID()
    let second = UUID()
    for _ in 0..<40 { #expect({ bucket.admit(connectorID: first, now: 10) }()) }
    #expect({ !bucket.admit(connectorID: first, now: 10) }())
    #expect({ bucket.admit(connectorID: second, now: 10) }())
    #expect({ !bucket.admit(connectorID: first, now: 10.049) }())
    #expect({ bucket.admit(connectorID: first, now: 10.05) }())
    #expect({ !bucket.admit(connectorID: first, now: 10.05) }())
    #expect({ bucket.admit(connectorID: first, now: 11) }())
  }
}

extension AdmissionTests {
  @Test func revocationAlsoRejectsAnAlreadyPendingVaultLookup() async throws {
    let id = UUID()
    let vault = SuspendedVault(id: id)
    let admission = RequestAdmission(vault: vault, now: { 0 })
    let pending = Task {
      await admission.admit(authorization: "Bearer " + String(repeating: "a", count: 64))
    }
    await vault.waitForLookup()
    try await admission.revokeConnection(id)
    await vault.finishLookup()
    let result = await pending.value
    if case .unauthorized = result {
    } else {
      Issue.record("A completed revocation must invalidate a pending lookup")
    }
  }
}

private actor SuspendedVault: TokenVault {
  let id: UUID
  private var lookup: CheckedContinuation<Void, Never>?
  private var waiting: CheckedContinuation<Void, Never>?
  init(id: UUID) { self.id = id }
  func insert(token: Data, connectorID: UUID) {}
  func authenticate(token: Data) async -> UUID? {
    await withCheckedContinuation { continuation in
      lookup = continuation
      waiting?.resume()
      waiting = nil
    }
    return id
  }
  func revoke(connectorID: UUID) {}
  func connections() -> [ConnectionMetadata] { [] }
  func waitForLookup() async {
    if lookup != nil { return }
    await withCheckedContinuation { waiting = $0 }
  }
  func finishLookup() {
    lookup?.resume()
    lookup = nil
  }
}

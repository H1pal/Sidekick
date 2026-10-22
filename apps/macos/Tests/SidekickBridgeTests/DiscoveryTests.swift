import Darwin
import Foundation
import Testing

@testable import SidekickBridge

struct DiscoveryTests {
  @Test func restartChangesInstancePublishesExactMetadataAndPreservesOtherOwner() async throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let vault = InMemoryTokenVault()
    let first = LoopbackBridge(appVersion: "test", discoveryDirectory: directory, vault: vault)
    let credential = try await first.createConnection()
    let endpoint = try await first.start()
    let file = directory.appendingPathComponent("bridge.json")
    let data = try Data(contentsOf: file)
    #expect(try JSONDecoder().decode(BridgeEndpoint.self, from: data) == endpoint)
    let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    #expect(Set(object.keys) == ["port", "server_instance_id", "protocol_version"])
    #expect(!String(decoding: data, as: UTF8.self).contains(credential.token))
    #expect(try permissions(directory) == 0o700)
    #expect(try permissions(file) == 0o600)
    let second = LoopbackBridge(appVersion: "test", discoveryDirectory: directory, vault: vault)
    let next = try await second.start()
    #expect(next.serverInstanceID != endpoint.serverInstanceID)
    #expect(next.port != endpoint.port)
    try await first.stop()
    #expect(try JSONDecoder().decode(BridgeEndpoint.self, from: Data(contentsOf: file)) == next)
    #expect(try await request(next, token: credential.token).1.statusCode == 200)
    try await second.stop()
    #expect(!FileManager.default.fileExists(atPath: file.path))
    let restarted = try await second.start()
    #expect(restarted.serverInstanceID != next.serverInstanceID)
    #expect(try await request(restarted, token: credential.token).1.statusCode == 200)
    try await second.stop()
  }

  @Test func symlinkedDirectoryAndFileAreRejectedWithoutModifyingTargets() async throws {
    let target = temporaryDirectory()
    let link = temporaryDirectory()
    try FileManager.default.createDirectory(at: target, withIntermediateDirectories: false)
    defer {
      try? FileManager.default.removeItem(at: link)
      try? FileManager.default.removeItem(at: target)
    }
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
    let discovery = EndpointDiscovery(directory: link)
    let endpoint = BridgeEndpoint(port: 1234, serverInstanceID: UUID(), protocolVersion: 1)
    #expect(throws: (any Error).self) { try discovery.publish(endpoint) }
    #expect(
      !FileManager.default.fileExists(atPath: target.appendingPathComponent("bridge.json").path))
    try FileManager.default.removeItem(at: link)
    try FileManager.default.createDirectory(at: link, withIntermediateDirectories: false)
    let sentinel = target.appendingPathComponent("sentinel")
    let original = Data("untouched".utf8)
    try original.write(to: sentinel)
    try FileManager.default.createSymbolicLink(
      at: link.appendingPathComponent("bridge.json"), withDestinationURL: sentinel)
    #expect(throws: (any Error).self) { try discoveryReplacingFile(link).publish(endpoint) }
    #expect(throws: (any Error).self) {
      try discoveryReplacingFile(link).remove(ifOwnedBy: endpoint.serverInstanceID)
    }
    #expect(try Data(contentsOf: sentinel) == original)
  }

  private func discoveryReplacingFile(_ directory: URL) -> EndpointDiscovery {
    EndpointDiscovery(directory: directory)
  }
}
func permissions(_ url: URL) throws -> Int {
  let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
  return try #require(attributes[.posixPermissions] as? Int)
}

extension DiscoveryTests {
  @Test func symlinkedAncestorCannotRedirectDiscovery() throws {
    let root = temporaryDirectory()
    let target = temporaryDirectory()
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
    try FileManager.default.createDirectory(at: target, withIntermediateDirectories: false)
    defer {
      try? FileManager.default.removeItem(at: root)
      try? FileManager.default.removeItem(at: target)
    }
    let link = root.appendingPathComponent("redirect")
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
    let discovery = EndpointDiscovery(directory: link.appendingPathComponent("sidekick"))
    let endpoint = BridgeEndpoint(port: 1234, serverInstanceID: UUID(), protocolVersion: 1)
    #expect(throws: (any Error).self) { try discovery.publish(endpoint) }
    #expect(
      !FileManager.default.fileExists(
        atPath: target.appendingPathComponent("sidekick/bridge.json").path))
  }
}

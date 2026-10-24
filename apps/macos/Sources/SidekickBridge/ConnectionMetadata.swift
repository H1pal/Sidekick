import Foundation

public struct ConnectionMetadata: Identifiable, Equatable, Sendable {
  public let connectorID: UUID
  public let createdAt: Date
  public var id: UUID { connectorID }
  public init(connectorID: UUID, createdAt: Date) {
    self.connectorID = connectorID
    self.createdAt = createdAt
  }
}

/// A newly generated secret, never an export of an existing connection.
public struct ConnectionCredential: Sendable, CustomStringConvertible,
  CustomDebugStringConvertible, CustomReflectable
{
  public let connectorID: UUID
  public let token: String
  public init(connectorID: UUID, token: String) {
    self.connectorID = connectorID
    self.token = token
  }
  public var description: String { "ConnectionCredential(\(connectorID), <redacted>)" }
  public var debugDescription: String { description }
  public var customMirror: Mirror {
    Mirror(self, children: ["connectorID": connectorID, "token": "<redacted>"])
  }
}

public enum BridgeDiscoveryLocation {
  public static func applicationSupportDirectory() throws -> URL {
    guard
      let base = FileManager.default.urls(
        for: .applicationSupportDirectory,
        in: .userDomainMask
      ).first, base.isFileURL
    else { throw CocoaError(.fileNoSuchFile) }
    return base.appendingPathComponent("Sidekick", isDirectory: true)
  }
}

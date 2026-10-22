import Foundation

public struct BridgeEndpoint: Codable, Equatable, Sendable {
  public let port: UInt16
  public let serverInstanceID: UUID
  public let protocolVersion: Int
  public var url: URL { URL(string: "http://127.0.0.1:\(port)/v1/health")! }
  enum CodingKeys: String, CodingKey {
    case port
    case serverInstanceID = "server_instance_id"
    case protocolVersion = "protocol_version"
  }
}

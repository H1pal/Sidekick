import Foundation
import Testing

@testable import SidekickBridge

struct LoopbackBridgeTests {
  @Test func healthRequiresAuthenticationAndRevocationIsImmediate() async throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let bridge = LoopbackBridge(
      appVersion: "0.1-test", discoveryDirectory: directory, vault: InMemoryTokenVault())
    let credential = try await bridge.createConnection()
    #expect(credential.token.count == 64)
    let endpoint = try await bridge.start()
    #expect(endpoint.port > 0)
    let absent = try await request(endpoint)
    #expect(absent.1.statusCode == 401)
    #expect(absent.1.value(forHTTPHeaderField: "WWW-Authenticate") == "Bearer")
    #expect(try errorCode(absent.0) == "UNAUTHORIZED")
    let valid = try await request(endpoint, token: credential.token)
    #expect(valid.1.statusCode == 200)
    let body = try #require(JSONSerialization.jsonObject(with: valid.0) as? [String: Any])
    #expect(Set(body.keys) == ["protocol_version", "server_instance_id", "app_version"])
    #expect(body["server_instance_id"] as? String == endpoint.serverInstanceID.uuidString)
    #expect(body["app_version"] as? String == "0.1-test")
    await #expect(throws: Never.self) { try await bridge.revokeConnection(credential.connectorID) }
    #expect(try await request(endpoint, token: credential.token).1.statusCode == 401)
    try await bridge.stop()
  }
}

func temporaryDirectory() -> URL {
  URL(fileURLWithPath: "/private/tmp", isDirectory: true).appendingPathComponent(
    "sidekick-bridge-test-\(UUID().uuidString)", isDirectory: true)
}

func request(
  _ endpoint: BridgeEndpoint, token: String? = nil, path: String = "/v1/health",
  method: String = "GET", headers: [String: String] = [:], body: Data? = nil
) async throws -> (Data, HTTPURLResponse) {
  let url = URL(string: "http://127.0.0.1:\(endpoint.port)\(path)")!
  var request = URLRequest(url: url)
  request.httpMethod = method
  request.timeoutInterval = 3
  if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
  for (key, value) in headers { request.setValue(value, forHTTPHeaderField: key) }
  request.httpBody = body
  let configuration = URLSessionConfiguration.ephemeral
  configuration.connectionProxyDictionary = [:]
  let session = URLSession(configuration: configuration)
  defer { session.invalidateAndCancel() }
  let result = try await session.data(for: request)
  return (result.0, try #require(result.1 as? HTTPURLResponse))
}
func errorCode(_ body: Data) throws -> String {
  let object = try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
  let error = try #require(object["error"] as? [String: Any])
  #expect(UUID(uuidString: error["request_id"] as? String ?? "") != nil)
  return try #require(error["code"] as? String)
}

extension LoopbackBridgeTests {
  @Test func everyRouteAuthenticatesBeforeRoutingAndBrowserRequestsAreRejected() async throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let bridge = LoopbackBridge(
      appVersion: "test", discoveryDirectory: directory, vault: InMemoryTokenVault())
    let credential = try await bridge.createConnection()
    let endpoint = try await bridge.start()
    for token in [nil, "", "wrong", String(repeating: "a", count: 64)] {
      let response = try await request(endpoint, token: token, path: "/missing")
      #expect(response.1.statusCode == 401)
    }
    #expect(
      try await request(endpoint, token: credential.token, path: "/missing").1.statusCode == 404)
    for host in ["localhost:\(endpoint.port)", "127.0.0.1:1", "evil.example", "127.0.0.1"] {
      #expect(
        try await request(endpoint, token: credential.token, headers: ["Host": host]).1.statusCode
          == 403)
    }
    for origin in ["https://example.com", "null", ""] {
      let response = try await request(
        endpoint, token: credential.token, headers: ["Origin": origin])
      #expect(response.1.statusCode == 403)
      #expect(response.1.value(forHTTPHeaderField: "Access-Control-Allow-Origin") == nil)
    }
    #expect(
      try await request(endpoint, token: credential.token, method: "OPTIONS").1.statusCode == 403)
    #expect(try await request(endpoint, method: "OPTIONS").1.statusCode == 401)
    try await bridge.stop()
  }

  @Test func invalidJSONAndUnexpectedBodyHaveDistinctErrorsAndSizeBoundary() async throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let bridge = LoopbackBridge(
      appVersion: "test", discoveryDirectory: directory, vault: InMemoryTokenVault())
    let credential = try await bridge.createConnection()
    let endpoint = try await bridge.start()
    let malformed = try await request(
      endpoint, token: credential.token, path: "/v1/health?secret=\(credential.token)",
      method: "POST", body: Data("{\"secret\":\"\(credential.token)".utf8))
    #expect(malformed.1.statusCode == 400)
    #expect(try errorCode(malformed.0) == "INVALID_JSON")
    #expect(!String(decoding: malformed.0, as: UTF8.self).contains(credential.token))
    let boundary = Data(("\"" + String(repeating: "x", count: 65534) + "\"").utf8)
    let schema = try await request(
      endpoint, token: credential.token, method: "POST", body: boundary)
    #expect(schema.1.statusCode == 422)
    #expect(try errorCode(schema.0) == "SCHEMA_VIOLATION")
    let oversized = try await request(
      endpoint, token: credential.token, method: "POST", body: Data(repeating: 120, count: 65537))
    #expect(oversized.1.statusCode == 413)
    #expect(try errorCode(oversized.0) == "BODY_TOO_LARGE")
    try await bridge.stop()
  }

  @Test func injectedClockProducesRealHTTP429AndRecovers() async throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let clock = TestClock()
    let bridge = LoopbackBridge(
      appVersion: "test", discoveryDirectory: directory, vault: InMemoryTokenVault(),
      now: { clock.now })
    let first = try await bridge.createConnection()
    let second = try await bridge.createConnection()
    #expect(first.connectorID != second.connectorID)
    #expect(first.token != second.token)
    let endpoint = try await bridge.start()
    for _ in 0..<40 { #expect(try await request(endpoint, token: first.token).1.statusCode == 200) }
    let limited = try await request(endpoint, token: first.token)
    #expect(limited.1.statusCode == 429)
    #expect(limited.1.value(forHTTPHeaderField: "Retry-After") == "1")
    #expect(try errorCode(limited.0) == "RATE_LIMITED")
    #expect(try await request(endpoint, token: second.token).1.statusCode == 200)
    clock.advance(by: 0.05)
    #expect(try await request(endpoint, token: first.token).1.statusCode == 200)
    try await bridge.stop()
  }
}

final class TestClock: @unchecked Sendable {
  private let lock = NSLock()
  private var value: TimeInterval = 0
  var now: TimeInterval { lock.withLock { value } }
  func advance(by duration: TimeInterval) { lock.withLock { value += duration } }
}

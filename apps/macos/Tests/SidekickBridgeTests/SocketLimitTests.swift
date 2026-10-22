import Darwin
import Foundation
import Testing

@testable import SidekickBridge

struct SocketLimitTests {
  @Test func hugeContentLengthRejectsWithoutReceivingBodyAndClosesTheSocket() async throws {
    try await assertEarlyRejection(framing: "Content-Length: 1000000000\r\n", body: "")
  }

  @Test func chunkedBodyRejectsBeforeFinalChunkAndClosesTheSocket() async throws {
    let chunk = "2000\r\n" + String(repeating: "x", count: 8192) + "\r\n"
    try await assertEarlyRejection(
      framing: "Transfer-Encoding: chunked\r\n", body: String(repeating: chunk, count: 9))
  }

  @Test func unauthenticatedLargeBodyIsRejectedWithoutReadingIt() async throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let bridge = LoopbackBridge(
      appVersion: "test", discoveryDirectory: directory, vault: InMemoryTokenVault())
    let endpoint = try await bridge.start()
    let result = try await rawExchange(
      port: endpoint.port,
      request:
        "POST /unknown HTTP/1.1\r\nHost: 127.0.0.1:\(endpoint.port)\r\nContent-Length: 1000000000\r\n\r\n"
    )
    #expect(result.response.hasPrefix("HTTP/1.1 401"))
    #expect(result.closed)
    try await bridge.stop()
  }

  private func assertEarlyRejection(framing: String, body: String) async throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let bridge = LoopbackBridge(
      appVersion: "test", discoveryDirectory: directory, vault: InMemoryTokenVault())
    let credential = try await bridge.createConnection()
    let endpoint = try await bridge.start()
    let raw =
      "POST /v1/health HTTP/1.1\r\nHost: 127.0.0.1:\(endpoint.port)\r\nAuthorization: Bearer \(credential.token)\r\n\(framing)\r\n\(body)"
    let result = try await rawExchange(port: endpoint.port, request: raw)
    #expect(result.response.hasPrefix("HTTP/1.1 413"))
    #expect(result.response.contains("BODY_TOO_LARGE"))
    #expect(
      result.closed,
      "Server must close after its early 413, without waiting for the rest of the request")
    #expect(!result.response.contains(credential.token))
    try await bridge.stop()
  }
}

/// Test-only raw HTTP sender: production parsing is exclusively NIOHTTP1.
func rawExchange(port: UInt16, request: String) async throws -> (response: String, closed: Bool) {
  try await Task.detached {
    let fd = socket(AF_INET, SOCK_STREAM, 0)
    guard fd >= 0 else { throw SocketTestError.system(errno) }
    defer { close(fd) }
    var timeout = timeval(tv_sec: 2, tv_usec: 0)
    var noSignal: Int32 = 1
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
    setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &noSignal, socklen_t(MemoryLayout<Int32>.size))
    var address = sockaddr_in()
    address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
    address.sin_family = sa_family_t(AF_INET)
    address.sin_port = port.bigEndian
    inet_pton(AF_INET, "127.0.0.1", &address.sin_addr)
    let connected = withUnsafePointer(to: &address) { pointer in
      pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
        connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
      }
    }
    guard connected == 0 else { throw SocketTestError.system(errno) }
    let bytes = Array(request.utf8)
    try bytes.withUnsafeBytes { pointer in
      var sent = 0
      while sent < pointer.count {
        let count = send(fd, pointer.baseAddress!.advanced(by: sent), pointer.count - sent, 0)
        guard count > 0 else { throw SocketTestError.system(errno) }
        sent += count
      }
    }
    var result = Data()
    var buffer = [UInt8](repeating: 0, count: 4096)
    while result.count < 100000 {
      let count = recv(fd, &buffer, buffer.count, 0)
      if count == 0 { return (String(decoding: result, as: UTF8.self), true) }
      if count < 0 { return (String(decoding: result, as: UTF8.self), errno == ECONNRESET) }
      result.append(contentsOf: buffer.prefix(count))
    }
    return (String(decoding: result, as: UTF8.self), false)
  }.value
}
enum SocketTestError: Error { case system(Int32) }

extension SocketLimitTests {
  @Test func stopClosesPartialHeaderAndBodyConnectionsAndCanStartAgain() async throws {
    let directory = temporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let bridge = LoopbackBridge(
      appVersion: "test", discoveryDirectory: directory, vault: InMemoryTokenVault())
    let credential = try await bridge.createConnection()
    let endpoint = try await bridge.start()
    let partialHeader = try openPartialRequest(
      port: endpoint.port, bytes: "GET /v1/health HTTP/1.1\r\nHo")
    defer { close(partialHeader) }
    let partialBody = try openPartialRequest(
      port: endpoint.port,
      bytes:
        "POST /v1/health HTTP/1.1\r\nHost: 127.0.0.1:\(endpoint.port)\r\nAuthorization: Bearer \(credential.token)\r\nContent-Length: 65536\r\n\r\nx"
    )
    defer { close(partialBody) }
    #expect(try await request(endpoint, token: credential.token).1.statusCode == 200)
    let clock = ContinuousClock()
    let start = clock.now
    try await bridge.stop()
    #expect(start.duration(to: clock.now) < .seconds(2))
    var byte: UInt8 = 0
    #expect(recv(partialHeader, &byte, 1, 0) == 0)
    #expect(recv(partialBody, &byte, 1, 0) == 0)
    let restarted = try await bridge.start()
    #expect(restarted.serverInstanceID != endpoint.serverInstanceID)
    #expect(try await request(restarted, token: credential.token).1.statusCode == 200)
    try await bridge.stop()
  }
}

private func openPartialRequest(port: UInt16, bytes: String) throws -> Int32 {
  let fd = socket(AF_INET, SOCK_STREAM, 0)
  guard fd >= 0 else { throw SocketTestError.system(errno) }
  var timeout = timeval(tv_sec: 2, tv_usec: 0)
  setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
  var address = sockaddr_in()
  address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
  address.sin_family = sa_family_t(AF_INET)
  address.sin_port = port.bigEndian
  inet_pton(AF_INET, "127.0.0.1", &address.sin_addr)
  let result = withUnsafePointer(to: &address) { pointer in
    pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
      connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
    }
  }
  guard result == 0 else {
    close(fd)
    throw SocketTestError.system(errno)
  }
  let sent = bytes.withCString { send(fd, $0, strlen($0), 0) }
  guard sent == bytes.utf8.count else {
    close(fd)
    throw SocketTestError.system(errno)
  }
  return fd
}

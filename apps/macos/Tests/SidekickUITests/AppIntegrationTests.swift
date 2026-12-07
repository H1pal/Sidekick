import AppKit
import Darwin
import Foundation
import SidekickCore
import Testing

@testable import SidekickBridge
@testable import SidekickUI

extension CompanionPanelTests {
  @Test func constructingSettingsAndUpdatingPanelNeverStealsFocusAndCloseDiscardsToken()
    async throws
  {
    let frontmost = try #require(NSWorkspace.shared.frontmostApplication)
    let controller = makeController(FakeCompanionBridge())
    await controller.start()
    await controller.createConnection()
    let settings = ConnectionWindow(controller: controller)
    let panel = CompanionPanel(screenFrame: try #require(NSScreen.main).visibleFrame)
    defer {
      settings.close()
      panel.close()
    }
    panel.show()
    panel.update(project: nil, status: controller.statusText)
    try await Task.sleep(for: .milliseconds(100))
    #expect(!settings.window.isVisible)
    #expect(!panel.isKeyWindow)
    #expect(
      NSWorkspace.shared.frontmostApplication?.processIdentifier == frontmost.processIdentifier)
    settings.close()
    #expect(controller.newCredential == nil)
    await controller.stop()
  }

  @Test func explicitSettingsActionFocusesOnlyTheSettingsWindow() async throws {
    try await withAppKitEventLoop {
      let frontmost = try #require(NSWorkspace.shared.frontmostApplication)
      let controller = makeController(FakeCompanionBridge())
      let settings = ConnectionWindow(controller: controller)
      defer {
        settings.close()
        frontmost.activate(options: [])
        pumpAppKitEvents(for: 0.15)
        #expect(
          NSWorkspace.shared.frontmostApplication?.processIdentifier == frontmost.processIdentifier)
      }
      #expect(!settings.window.isVisible)
      NSApplication.shared.setActivationPolicy(.accessory)
      settings.showFromUserAction()
      pumpAppKitEvents(for: 0.2)
      #expect(settings.window.isVisible)
      #expect(settings.window.isKeyWindow)
      #expect(
        NSWorkspace.shared.frontmostApplication?.processIdentifier
          == ProcessInfo.processInfo.processIdentifier)
    }
  }

  @Test func menuTrackingDefersUpdatesAndUnchangedPresentationKeepsItems() throws {
    let parent = NSMenu()
    let project = UUID()
    let server = UUID()
    var projection = CompanionProjection()
    let initial = projection.projects(
      from: makeState(
        server: server,
        sessions: [try makeSession(project: project, statuses: [.running])]), now: 0)
    let finished = projection.projects(
      from: makeState(
        server: server,
        sessions: [try makeSession(project: project, statuses: [.failed])]), now: 1)
    let projectMenu = CompanionProjectMenu(trackingParent: parent) { _ in }
    projectMenu.update(projects: initial, selectedProjectID: project)
    let item = try #require(projectMenu.menu.items.first)
    let originalTitle = item.title
    projectMenu.update(projects: initial, selectedProjectID: project)
    #expect(projectMenu.menu.items.first === item)
    projectMenu.menuWillOpen(parent)
    projectMenu.menuWillOpen(projectMenu.menu)
    projectMenu.update(projects: finished, selectedProjectID: project)
    #expect(projectMenu.menu.items.first === item)
    #expect(item.title == originalTitle)
    projectMenu.menuDidClose(projectMenu.menu)
    #expect(item.title == originalTitle)
    projectMenu.menuDidClose(parent)
    #expect(projectMenu.menu.items.first === item)
    #expect(item.title != originalTitle)
    #expect(item.title.contains("실패"))
    #expect(item.state == .on)
  }

  @Test func hiddenPanelKeepsReceivingTCPEventsAndShutdownClosesTheRealServer() async throws {
    NSApplication.shared.setActivationPolicy(.accessory)
    let frontmost = try #require(NSWorkspace.shared.frontmostApplication)
    let directory = URL(fileURLWithPath: "/private/tmp", isDirectory: true)
      .appendingPathComponent("sidekick-ui-\(UUID())", isDirectory: true)
    let bridge = LoopbackBridge(
      appVersion: "test", discoveryDirectory: directory, vault: InMemoryTokenVault())
    let controller = CompanionController(bridge: bridge)
    let panel = CompanionPanel(screenFrame: try #require(NSScreen.main).visibleFrame)
    defer {
      panel.close()
      try? FileManager.default.removeItem(at: directory)
    }
    controller.didChange = {
      panel.update(project: controller.selectedProject, status: controller.statusText)
    }
    await controller.start()
    do {
      #expect(controller.availability == .running)
      let endpoint = try JSONDecoder().decode(
        BridgeEndpoint.self,
        from: Data(contentsOf: directory.appendingPathComponent("bridge.json")))
      let credential = try await bridge.createConnection()
      panel.show()
      panel.hide()
      let registration = try await uiRequest(
        endpoint: endpoint, token: credential.token,
        path: "/v1/sessions",
        data: JSONSerialization.data(withJSONObject: [
          "client_instance_id": UUID().uuidString, "plugin_version": "ui-test",
          "ide_build": "261.1",
          "protocol_version": 1, "capabilities": ["junit_status"],
        ]))
      #expect(registration.1.statusCode == 201)
      let object = try #require(
        JSONSerialization.jsonObject(with: registration.0) as? [String: Any])
      let sessionID = try #require(object["session_id"] as? String)
      let project = UUID()
      let run = UUID()
      let snapshot = RunSnapshot(
        snapshotID: UUID(), projects: [RunProject(projectID: project, displayName: "Hidden TCP")],
        runs: [])
      let snap = try await uiRequest(
        endpoint: endpoint, token: credential.token,
        path: "/v1/sessions/\(sessionID)/snapshot", method: "PUT",
        data: JSONEncoder().encode(snapshot))
      #expect(snap.1.statusCode == 200)
      // Establish the server epoch without a finish so only the following accepted event announces.
      await controller.refresh()
      let events = RunEventBatch(events: [
        RunEvent(
          eventID: UUID(), runID: run, projectID: project, sequence: 1,
          occurredAt: "2026-10-22T10:00:00Z",
          data: .started(
            RunStartedData(displayName: "Synthetic JUnit", startedAt: "2026-10-22T10:00:00Z"))),
        RunEvent(
          eventID: UUID(), runID: run, projectID: project, sequence: 2,
          occurredAt: "2026-10-22T10:00:01Z",
          data: .finished(
            RunFinishedData(
              status: .failed,
              finishedAt: "2026-10-22T10:00:01Z",
              counts: RunCounts(passed: 0, failed: 1, skipped: 0, total: 1), reason: .testFailure))),
      ])
      let data = try JSONEncoder().encode(events)
      let acceptedAt = ContinuousClock.now
      #expect(
        try await uiRequest(
          endpoint: endpoint, token: credential.token,
          path: "/v1/sessions/\(sessionID)/events", data: data
        ).1.statusCode == 200)
      let deadline = ContinuousClock.now.advanced(by: .seconds(3))
      while controller.selectedProject?.status != .failed && ContinuousClock.now < deadline {
        try await Task.sleep(for: .milliseconds(10))
      }
      let elapsed = acceptedAt.duration(to: .now)
      print("isolated hidden-panel TCP acceptance-to-observation: \(elapsed)")
      #expect(controller.selectedProject?.status == .failed)
      #expect(controller.selectedProject?.failedRunIDs.count == 1)
      #expect(!panel.isVisible)
      #expect(
        try await uiRequest(
          endpoint: endpoint, token: credential.token,
          path: "/v1/sessions/\(sessionID)/events", data: data
        ).1.statusCode == 200)
      await controller.refresh()
      panel.show()
      #expect(panel.title.contains("실패"))
      #expect(controller.selectedProject?.failedRunIDs.count == 1)
      #expect(!panel.isKeyWindow)
      #expect(
        NSWorkspace.shared.frontmostApplication?.processIdentifier == frontmost.processIdentifier)
      try await bridge.revokeConnection(credential.connectorID)
      #expect(
        try await uiRequest(
          endpoint: endpoint, token: credential.token,
          path: "/v1/sessions/\(sessionID)/heartbeat", data: nil
        ).1.statusCode == 401)
      await controller.refresh()
      #expect(controller.selectedProject?.connection == .offline)
      await controller.stop()
      #expect(
        !FileManager.default.fileExists(
          atPath: directory.appendingPathComponent("bridge.json").path))
      var connected = false
      do {
        _ = try await uiRequest(
          endpoint: endpoint, token: credential.token, path: "/v1/health", method: "GET", data: nil)
        connected = true
      } catch {}
      #expect(!connected)
    } catch {
      await controller.stop()
      throw error
    }
  }
}

private func uiRequest(
  endpoint: BridgeEndpoint, token: String, path: String, method: String = "POST", data: Data?
) async throws -> (Data, HTTPURLResponse) {
  var request = URLRequest(url: URL(string: "http://127.0.0.1:\(endpoint.port)\(path)")!)
  request.httpMethod = method
  request.httpBody = data
  request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
  request.setValue(UUID().uuidString, forHTTPHeaderField: "Idempotency-Key")
  request.setValue("application/json", forHTTPHeaderField: "Content-Type")
  request.timeoutInterval = 2
  let (body, response) = try await URLSession.shared.data(for: request)
  return (body, try #require(response as? HTTPURLResponse))
}

@MainActor
private func pumpAppKitEvents(for duration: TimeInterval) {
  // Swift Testing does not run NSApplication.run(), so deliver the same activation
  // events that the packaged app receives before checking its real key window.
  let deadline = Date().addingTimeInterval(duration)
  while Date() < deadline {
    if let event = NSApplication.shared.nextEvent(
      matching: .any,
      until: Date().addingTimeInterval(0.01), inMode: .default, dequeue: true)
    {
      NSApplication.shared.sendEvent(event)
    }
  }
}

@MainActor
private func withAppKitEventLoop(_ body: @escaping @MainActor () throws -> Void) async throws {
  if NSApplication.shared.isRunning {
    try body()
    return
  }
  // The test process needs AppKit's event loop for activation and later async
  // tests. Keep one loop for the process lifetime; stopping it also wakes/stops
  // the outer async-main run loop on Swift 6.1 before later tests can finish.
  try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
    // Enter from a CF callout, not a main-queue block: async tests must be able
    // to reenter the main dispatch queue while AppKit pumps events.
    CFRunLoopPerformBlock(CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue) {
      CFRunLoopPerformBlock(CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue) {
        continuation.resume(with: Result { try body() })
      }
      NSApplication.shared.run()
    }
    CFRunLoopWakeUp(CFRunLoopGetMain())
  }
}

import AppKit
import Testing

@testable import SidekickUI

@Suite(.serialized)
@MainActor
struct CompanionPanelTests {
  @Test func showingPanelPreservesAnotherApplicationsFocus() async throws {
    NSApplication.shared.setActivationPolicy(.accessory)
    let screen = try #require(NSScreen.main)
    let frontmost = try #require(NSWorkspace.shared.frontmostApplication)
    #expect(frontmost.processIdentifier != ProcessInfo.processInfo.processIdentifier)
    let panel = CompanionPanel(screenFrame: screen.visibleFrame)
    defer { panel.close() }
    panel.show()
    try await Task.sleep(for: .milliseconds(150))
    #expect(panel.isVisible)
    #expect(!panel.isKeyWindow)
    #expect(
      NSWorkspace.shared.frontmostApplication?.processIdentifier == frontmost.processIdentifier)
  }

  @Test func hiddenPanelCanBeShownAgain() throws {
    NSApplication.shared.setActivationPolicy(.accessory)
    let screen = try #require(NSScreen.main)
    let panel = CompanionPanel(screenFrame: screen.visibleFrame)
    defer { panel.close() }
    panel.show()
    #expect(panel.isVisible)
    panel.hide()
    #expect(!panel.isVisible)
    panel.show()
    #expect(panel.isVisible)
  }

  @Test func resetRecoversAWindowOutsideEveryDisplay() throws {
    NSApplication.shared.setActivationPolicy(.accessory)
    let screen = try #require(NSScreen.main)
    let panel = CompanionPanel(screenFrame: screen.visibleFrame)
    defer { panel.close() }
    panel.setFrameOrigin(CGPoint(x: -100000, y: -100000))
    panel.restorePosition(in: screen.visibleFrame)
    panel.show()
    #expect(screen.visibleFrame.contains(panel.frame))
    #expect(panel.isVisible)
  }
}

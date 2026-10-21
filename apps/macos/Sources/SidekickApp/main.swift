import AppKit
import SidekickUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
  private var panel: CompanionPanel?
  private var statusItem: NSStatusItem?
  private var visibilityItem: NSMenuItem?

  func applicationDidFinishLaunching(_ notification: Notification) {
    guard let screen = NSScreen.main else {
      NSApplication.shared.terminate(nil)
      return
    }
    panel = CompanionPanel(screenFrame: screen.visibleFrame)
    configureMenu()
    panel?.show()
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(screenParametersChanged),
      name: NSApplication.didChangeScreenParametersNotification,
      object: nil
    )
  }

  func applicationWillTerminate(_ notification: Notification) {
    NotificationCenter.default.removeObserver(self)
    panel?.close()
  }

  private func configureMenu() {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    item.button?.image = NSImage(
      systemSymbolName: "pawprint.fill", accessibilityDescription: "Sidekick")
    item.button?.toolTip = "Sidekick 개발용 패널 · IDEA 미연결"
    let menu = NSMenu()
    let label = NSMenuItem(title: "Sidekick · IDEA 미연결", action: nil, keyEquivalent: "")
    label.isEnabled = false
    menu.addItem(label)
    menu.addItem(.separator())
    visibilityItem = addItem("동반자 숨기기", action: #selector(toggleVisibility), to: menu)
    addItem("기본 위치로 복구", action: #selector(restorePosition), to: menu)
    menu.addItem(.separator())
    addItem("Sidekick 종료", action: #selector(quit), to: menu, key: "q")
    item.menu = menu
    statusItem = item
  }

  @discardableResult
  private func addItem(
    _ title: String, action: Selector, to menu: NSMenu, key: String = ""
  ) -> NSMenuItem {
    let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
    item.target = self
    menu.addItem(item)
    return item
  }

  @objc private func toggleVisibility() {
    guard let panel else { return }
    if panel.isVisible {
      panel.hide()
      visibilityItem?.title = "동반자 보이기"
    } else {
      panel.show()
      visibilityItem?.title = "동반자 숨기기"
    }
  }

  @objc private func restorePosition() {
    guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
    panel?.restorePosition(in: screen.visibleFrame)
    panel?.show()
    visibilityItem?.title = "동반자 숨기기"
  }

  @objc private func screenParametersChanged(_ notification: Notification) {
    guard let panel, let screen = panel.screen ?? NSScreen.main ?? NSScreen.screens.first else {
      return
    }
    panel.constrainPosition(to: screen.visibleFrame)
  }

  @objc private func quit() {
    NSApplication.shared.terminate(nil)
  }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.setActivationPolicy(.accessory)
app.delegate = delegate
app.run()

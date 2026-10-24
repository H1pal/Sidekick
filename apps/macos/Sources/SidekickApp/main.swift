import AppKit
import SidekickBridge
import SidekickUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
  private var panel: CompanionPanel?
  private var statusItem: NSStatusItem?
  private var controller: CompanionController?
  private var connectionWindow: ConnectionWindow?
  private var statusLabel: NSMenuItem?
  private var projectsMenu: CompanionProjectMenu?
  private var terminating = false
  private var startupTask: Task<Void, Never>?
  private var visibilityItem: NSMenuItem?

  func applicationDidFinishLaunching(_ notification: Notification) {
    guard let screen = NSScreen.main else {
      NSApplication.shared.terminate(nil)
      return
    }
    panel = CompanionPanel(screenFrame: screen.visibleFrame)
    configureController()
    configureMenu()
    panel?.show()
    startupTask = Task {
      guard !Task.isCancelled, !terminating else { return }
      await controller?.start()
      updateStatus()
    }
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(screenParametersChanged),
      name: NSApplication.didChangeScreenParametersNotification,
      object: nil
    )
  }

  private func configureController() {
    do {
      let bridge = LoopbackBridge(
        appVersion: "0.0.1",
        discoveryDirectory: try BridgeDiscoveryLocation.applicationSupportDirectory())
      let controller = CompanionController(bridge: bridge)
      self.controller = controller
      controller.didChange = { [weak self] in self?.updateStatus() }
    } catch {
      // The menu remains available for a recoverable startup failure.
    }
  }

  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    guard !terminating else { return .terminateLater }
    terminating = true
    startupTask?.cancel()
    connectionWindow?.close()
    Task {
      await controller?.stop()
      sender.reply(toApplicationShouldTerminate: true)
    }
    return .terminateLater
  }

  func applicationWillTerminate(_ notification: Notification) {
    NotificationCenter.default.removeObserver(self)
    controller?.discardCredential()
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
    statusLabel = label
    menu.addItem(.separator())
    let projectItem = NSMenuItem(title: "표시 프로젝트", action: nil, keyEquivalent: "")
    let projectMenu = CompanionProjectMenu(trackingParent: menu) { [weak self] id in
      self?.controller?.selectProject(id)
    }
    projectItem.submenu = projectMenu.menu
    projectsMenu = projectMenu
    menu.addItem(projectItem)
    addItem("프로젝트 및 연결 관리…", action: #selector(openConnections), to: menu)
    addItem("로컬 연결 다시 시작", action: #selector(retryBridge), to: menu)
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

  private func updateStatus() {
    let status = controller?.statusText ?? "로컬 연결 설정 실패 · 다시 시작 필요"
    statusLabel?.title = "Sidekick · \(status)"
    statusItem?.button?.toolTip = status
    panel?.update(project: controller?.selectedProject, status: status)
    projectsMenu?.update(
      projects: controller?.projects ?? [], selectedProjectID: controller?.selectedProjectID)
  }
  @objc private func openConnections() {
    guard let controller else { return }
    if connectionWindow == nil { connectionWindow = ConnectionWindow(controller: controller) }
    connectionWindow?.showFromUserAction()
  }
  @objc private func retryBridge() {
    guard !terminating else { return }
    if controller == nil { configureController() }
    Task {
      await controller?.start()
      updateStatus()
    }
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

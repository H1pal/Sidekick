import AppKit
import Foundation

/// Preserve the current menu selection while AppKit tracks a menu.
@MainActor
public final class CompanionProjectMenu: NSObject, NSMenuDelegate {
  public let menu = NSMenu()
  private let onSelect: (UUID) -> Void
  private var trackingMenus: Set<ObjectIdentifier> = []
  private var pending = MenuPresentation(projects: [], selectedProjectID: nil)
  private var displayed = MenuPresentation(projects: [], selectedProjectID: nil)

  public init(trackingParent: NSMenu, onSelect: @escaping (UUID) -> Void) {
    self.onSelect = onSelect
    super.init()
    menu.delegate = self
    trackingParent.delegate = self
  }

  public func update(projects: [CompanionProject], selectedProjectID: UUID?) {
    pending = MenuPresentation(projects: projects, selectedProjectID: selectedProjectID)
    if trackingMenus.isEmpty { applyPendingPresentation() }
  }

  public func menuWillOpen(_ menu: NSMenu) {
    trackingMenus.insert(ObjectIdentifier(menu))
  }

  public func menuDidClose(_ menu: NSMenu) {
    trackingMenus.remove(ObjectIdentifier(menu))
    if trackingMenus.isEmpty { applyPendingPresentation() }
  }

  private func applyPendingPresentation() {
    guard pending != displayed else { return }
    let existing = Dictionary(
      uniqueKeysWithValues: menu.items.compactMap { item in
        (item.representedObject as? UUID).map { ($0, item) }
      })
    let items = pending.projects.map { project in
      let item = existing[project.id] ?? NSMenuItem()
      item.title =
        "\(project.name) · \(project.id.uuidString.prefix(8)) · \(project.statusText) · 실패 \(project.failedRunIDs.count)"
      item.action = #selector(selectProject(_:))
      item.target = self
      item.representedObject = project.id
      item.state = pending.selectedProjectID == project.id ? .on : .off
      return item
    }
    menu.removeAllItems()
    for item in items { menu.addItem(item) }
    displayed = pending
  }

  @objc private func selectProject(_ item: NSMenuItem) {
    guard let id = item.representedObject as? UUID else { return }
    onSelect(id)
  }
}

private struct MenuPresentation: Equatable {
  let projects: [CompanionProject]
  let selectedProjectID: UUID?
}

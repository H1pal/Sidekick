import AppKit
import SidekickCore
import SwiftUI

@MainActor
public final class CompanionPanel: NSPanel {
  public init(screenFrame: CGRect) {
    super.init(
      contentRect: PanelPlacement.defaultFrame(in: screenFrame),
      styleMask: [.borderless, .nonactivatingPanel],
      backing: .buffered,
      defer: false
    )
    title = "Sidekick · IDEA 미연결"
    level = .floating
    collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    hidesOnDeactivate = false
    isReleasedWhenClosed = false
    isOpaque = false
    backgroundColor = .clear
    hasShadow = false
    contentView = BadgeHostingView(rootView: CompanionBadge())
  }

  public override var canBecomeKey: Bool { false }
  public override var canBecomeMain: Bool { false }

  public func update(project: CompanionProject?, status: String) {
    title = "Sidekick · \(status)"
    (contentView as? BadgeHostingView)?.rootView = CompanionBadge(project: project, status: status)
  }

  public func show() {
    orderFrontRegardless()
  }

  public func hide() {
    orderOut(nil)
  }

  public func restorePosition(in screenFrame: CGRect) {
    setFrame(PanelPlacement.defaultFrame(in: screenFrame), display: true)
  }

  public func constrainPosition(to screenFrame: CGRect) {
    setFrame(PanelPlacement.constrainedFrame(frame, to: screenFrame), display: true)
  }
}

private struct CompanionBadge: View {
  var project: CompanionProject? = nil
  var status = "IDEA 미연결"
  var body: some View {
    ZStack {
      Circle().fill(Color.indigo)
      Image(systemName: "pawprint.fill")
        .font(.system(size: 30, weight: .medium))
        .foregroundStyle(.white)
      VStack {
        HStack {
          Spacer()
          if let count = project?.runningCount, count > 0 {
            Text("\(count)").font(.caption.bold()).padding(3).background(.blue, in: Capsule())
          }
          if let count = project?.failedRunIDs.count, count > 0 {
            Text("!\(count)").font(.caption.bold()).padding(3).background(.red, in: Capsule())
          }
        }
        Spacer()
        if let project {
          Image(systemName: symbol(for: project))
            .font(.caption.bold()).padding(3).background(.black.opacity(0.75), in: Capsule())
        }
      }.foregroundStyle(.white)
    }
    .padding(4)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(
      "Sidekick, \(project?.name ?? "프로젝트 없음"), \(status), 미확인 실패 \(project?.failedRunIDs.count ?? 0)개"
    )
    .help("\(project?.name ?? "Sidekick") · \(status) · 드래그로 이동 · 메뉴에서 프로젝트 및 연결 관리")
  }
  private func symbol(for project: CompanionProject) -> String {
    if project.connection != .connected { return "wifi.slash" }
    switch project.status {
    case .running: return "hourglass"
    case .passed: return project.successBadge ? "checkmark.seal.fill" : "checkmark"
    case .failed: return "exclamationmark.triangle.fill"
    case .cancelled: return "stop.circle"
    case .unknown: return "questionmark.circle"
    case .interrupted: return "bolt.slash"
    case nil: return "pause.circle"
    }
  }
}

private final class BadgeHostingView: NSHostingView<CompanionBadge> {
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

  override func mouseDown(with event: NSEvent) {
    window?.performDrag(with: event)
  }
}

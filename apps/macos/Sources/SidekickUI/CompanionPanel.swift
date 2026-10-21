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
  var body: some View {
    ZStack {
      Circle().fill(Color.indigo)
      Image(systemName: "pawprint.fill")
        .font(.system(size: 30, weight: .medium))
        .foregroundStyle(.white)
    }
    .padding(4)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Sidekick 기술 검증, IDEA 미연결")
    .help("IDEA 미연결 · 드래그로 이동 · 메뉴 막대에서 숨김 및 위치 복구")
  }
}

private final class BadgeHostingView: NSHostingView<CompanionBadge> {
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

  override func mouseDown(with event: NSEvent) {
    window?.performDrag(with: event)
  }
}

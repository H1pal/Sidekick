import CoreGraphics
import Testing

@testable import SidekickCore

@Test func defaultPositionUsesVisibleScreenEdges() {
  let screen = CGRect(x: 0, y: 24, width: 1440, height: 850)
  #expect(
    PanelPlacement.defaultFrame(in: screen)
      == CGRect(x: 1360, y: 40, width: 64, height: 64))
}

@Test func negativeScreenOriginIsPreserved() {
  let screen = CGRect(x: -1440, y: 0, width: 1440, height: 900)
  #expect(
    PanelPlacement.defaultFrame(in: screen)
      == CGRect(x: -80, y: 16, width: 64, height: 64))
}

@Test func offscreenPanelReturnsToVisibleArea() {
  let frame = CGRect(x: -2000, y: 1600, width: 64, height: 64)
  let screen = CGRect(x: 0, y: 24, width: 1440, height: 850)
  #expect(
    PanelPlacement.constrainedFrame(frame, to: screen)
      == CGRect(x: 16, y: 794, width: 64, height: 64))
}

@Test func onscreenPositionDoesNotJump() {
  let frame = CGRect(x: 200, y: 300, width: 64, height: 64)
  let screen = CGRect(x: 0, y: 24, width: 1440, height: 850)
  #expect(PanelPlacement.constrainedFrame(frame, to: screen) == frame)
}

@Test func oversizedPanelFitsRemainingScreen() {
  let frame = CGRect(x: -50, y: -50, width: 200, height: 200)
  let screen = CGRect(x: 20, y: 30, width: 100, height: 80)
  #expect(PanelPlacement.constrainedFrame(frame, to: screen) == screen)
}

@Test func narrowScreenReducesInsets() {
  let screen = CGRect(x: 0, y: 0, width: 70, height: 70)
  #expect(
    PanelPlacement.defaultFrame(in: screen)
      == CGRect(x: 3, y: 3, width: 64, height: 64))
}

@Test func removedLeftDisplayRecoversToPrimaryDisplay() {
  let frame = CGRect(x: -700, y: 300, width: 64, height: 64)
  let remainingScreen = CGRect(x: 0, y: 24, width: 1440, height: 850)
  let recovered = PanelPlacement.constrainedFrame(frame, to: remainingScreen)
  #expect(remainingScreen.contains(recovered))
  #expect(recovered.origin == CGPoint(x: 16, y: 300))
}

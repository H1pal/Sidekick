import CoreGraphics

public enum PanelPlacement {
  public static func defaultFrame(
    in screen: CGRect, size: CGFloat = 64, inset: CGFloat = 16
  ) -> CGRect {
    constrainedFrame(
      CGRect(x: screen.maxX - size - inset, y: screen.minY + inset, width: size, height: size),
      to: screen,
      inset: inset
    )
  }

  public static func constrainedFrame(
    _ frame: CGRect, to screen: CGRect, inset: CGFloat = 16
  ) -> CGRect {
    let width = min(frame.width, screen.width)
    let height = min(frame.height, screen.height)
    let horizontalInset = min(max(0, inset), max(0, (screen.width - width) / 2))
    let verticalInset = min(max(0, inset), max(0, (screen.height - height) / 2))
    let x = min(
      max(frame.minX, screen.minX + horizontalInset), screen.maxX - width - horizontalInset)
    let y = min(
      max(frame.minY, screen.minY + verticalInset), screen.maxY - height - verticalInset)
    return CGRect(x: x, y: y, width: width, height: height)
  }
}

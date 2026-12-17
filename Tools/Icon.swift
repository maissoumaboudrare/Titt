import AppKit

// Titt's original eye and camera cut-out at every native icon size.
let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
for side in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let n = side * scale
    let bitmap = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4,
      hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let ctx = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = ctx
    ctx.cgContext.scaleBy(x: CGFloat(n) / 1024, y: CGFloat(n) / 1024)
    let shape = NSBezierPath(
      roundedRect: NSRect(x: 88, y: 88, width: 848, height: 848), xRadius: 194, yRadius: 194)
    NSGradient(
      starting: NSColor(srgbRed: 0.03, green: 0.06, blue: 0.13, alpha: 1),
      ending: NSColor(srgbRed: 0.11, green: 0.18, blue: 0.29, alpha: 1))!.draw(in: shape, angle: 76)
    NSColor.white.withAlphaComponent(0.25).setStroke()
    shape.lineWidth = 8
    shape.stroke()
    NSColor.black.setFill()
    let notch = NSBezierPath(
      roundedRect: NSRect(x: 345, y: 808, width: 334, height: 200), xRadius: 56, yRadius: 56)
    shape.addClip()
    notch.fill()
    let outer = NSBezierPath()
    outer.move(to: NSPoint(x: 186, y: 494))
    outer.curve(
      to: NSPoint(x: 838, y: 494), controlPoint1: NSPoint(x: 350, y: 775),
      controlPoint2: NSPoint(x: 674, y: 775))
    outer.curve(
      to: NSPoint(x: 186, y: 494), controlPoint1: NSPoint(x: 674, y: 213),
      controlPoint2: NSPoint(x: 350, y: 213))
    outer.close()
    NSGradient(
      starting: NSColor(srgbRed: 0.18, green: 0.87, blue: 1, alpha: 1),
      ending: NSColor(srgbRed: 0.49, green: 1, blue: 0.72, alpha: 1))!.draw(in: outer, angle: 40)
    NSColor(srgbRed: 0.03, green: 0.06, blue: 0.12, alpha: 1).setFill()
    NSBezierPath(ovalIn: NSRect(x: 360, y: 342, width: 304, height: 304)).fill()
    NSColor.white.setFill()
    NSBezierPath(ovalIn: NSRect(x: 538, y: 525, width: 71, height: 71)).fill()
    NSGraphicsContext.restoreGraphicsState()
    try bitmap.representation(using: .png, properties: [:])!.write(
      to: folder.appendingPathComponent("icon_\(side)x\(side)\(scale == 2 ? "@2x" : "").png"))
  }
}

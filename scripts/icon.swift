import AppKit

let dir = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
for side in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let size = side * scale
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let cg = CGContext(
      data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    cg.scaleBy(x: CGFloat(size) / 100, y: CGFloat(size) / 100)
    func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> CGColor {
      CGColor(srgbRed: r, green: g, blue: b, alpha: 1)
    }
    cg.setFillColor(rgb(0.075, 0.23, 0.23))
    cg.addPath(
      CGPath(
        roundedRect: CGRect(x: 4, y: 4, width: 92, height: 92), cornerWidth: 21, cornerHeight: 21,
        transform: nil))
    cg.fillPath()
    for (i, y) in [36, 48, 60].enumerated() {
      cg.setStrokeColor(i == 2 ? rgb(0.91, 0.83, 0.64) : rgb(0.60, 0.82, 0.71))
      cg.setLineWidth(4)
      cg.setLineCap(.round)
      cg.move(to: CGPoint(x: 22, y: y))
      cg.addCurve(
        to: CGPoint(x: 49, y: y + 3), control1: CGPoint(x: 34, y: y - 6),
        control2: CGPoint(x: 38, y: y + 14))
      cg.addCurve(
        to: CGPoint(x: 78, y: y + 4), control1: CGPoint(x: 62, y: y - 10),
        control2: CGPoint(x: 63, y: y + 10))
      cg.strokePath()
    }
    let data = NSBitmapImageRep(cgImage: cg.makeImage()!).representation(
      using: .png, properties: [:])!
    try data.write(
      to: dir.appendingPathComponent("icon_\(side)x\(side)\(scale == 2 ? "@2x":"").png"))
  }
}

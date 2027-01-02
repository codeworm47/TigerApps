import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let space = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ value: Int, _ alpha: CGFloat = 1) -> CGColor {
  CGColor(
    colorSpace: space,
    components: [
      CGFloat(value >> 16 & 255) / 255, CGFloat(value >> 8 & 255) / 255,
      CGFloat(value & 255) / 255, alpha,
    ])!
}

let night = 0x12040F
let violet = 0x8B3DFF
let violetDeep = 0x5A20B8
let white = 0xFFFFFF
let lavender = 0xE3D0FF

func fillVertically(_ c: CGContext, top: (Int, CGFloat), bottom: (Int, CGFloat)) {
  let gradient = CGGradient(
    colorsSpace: space, colors: [color(top.0), color(bottom.0)] as CFArray, locations: [0, 1])!
  c.drawLinearGradient(
    gradient, start: CGPoint(x: 512, y: top.1), end: CGPoint(x: 512, y: bottom.1),
    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
}

func capsule(_ rect: CGRect) -> CGPath {
  let radius = min(rect.width, rect.height) / 2
  return CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func bubblePath() -> CGPath {
  let tail = CGMutablePath()
  tail.move(to: CGPoint(x: 290, y: 420))
  tail.addLine(to: CGPoint(x: 290, y: 222))
  tail.addQuadCurve(to: CGPoint(x: 330, y: 204), control: CGPoint(x: 290, y: 172))
  tail.addLine(to: CGPoint(x: 490, y: 340))
  tail.addLine(to: CGPoint(x: 490, y: 420))
  tail.closeSubpath()
  let head = CGPath(
    roundedRect: CGRect(x: 192, y: 318, width: 640, height: 430), cornerWidth: 178,
    cornerHeight: 178, transform: nil)
  let stem = CGPath(rect: CGRect(x: 490, y: 730, width: 44, height: 90), transform: nil)
  let bulb = CGPath(ellipseIn: CGRect(x: 460, y: 784, width: 104, height: 104), transform: nil)
  return head.union(tail).union(stem).union(bulb)
}

func eyesPath() -> CGPath {
  let eyes = CGMutablePath()
  eyes.addPath(capsule(CGRect(x: 360, y: 462, width: 84, height: 142)))
  eyes.addPath(capsule(CGRect(x: 580, y: 462, width: 84, height: 142)))
  return eyes
}

func drawBackground(_ c: CGContext) {
  fillVertically(c, top: (violet, 1024), bottom: (violetDeep, 0))
}

func drawSymbol(_ c: CGContext) {
  c.saveGState()
  c.setShadow(
    offset: CGSize(width: 0, height: -16 * c.ctm.a), blur: 56 * c.ctm.a, color: color(night, 0.35))
  c.addPath(bubblePath())
  c.setFillColor(color(white))
  c.fillPath()
  c.restoreGState()

  c.saveGState()
  c.addPath(bubblePath())
  c.clip()
  fillVertically(c, top: (white, 700), bottom: (lavender, 220))
  c.restoreGState()

  c.addPath(eyesPath())
  c.setFillColor(color(violetDeep))
  c.fillPath()
}

func drawMonochrome(_ c: CGContext) {
  c.addPath(bubblePath().subtracting(eyesPath()))
  c.setFillColor(color(white))
  c.fillPath()
}

func render(_ path: String, _ pixels: Int, opaque: Bool = false, _ draw: (CGContext) -> Void) {
  let alpha: CGImageAlphaInfo = opaque ? .noneSkipLast : .premultipliedLast
  let c = CGContext(
    data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: space,
    bitmapInfo: alpha.rawValue)!
  c.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)
  draw(c)
  let url = URL(fileURLWithPath: path)
  try! FileManager.default.createDirectory(
    at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
  let out = CGImageDestinationCreateWithURL(
    url as CFURL, UTType.png.identifier as CFString, 1, nil)!
  CGImageDestinationAddImage(out, c.makeImage()!, nil)
  precondition(CGImageDestinationFinalize(out), "Could not write \(path)")
}

func scaled(_ c: CGContext, _ factor: CGFloat, _ draw: (CGContext) -> Void) {
  c.saveGState()
  c.translateBy(x: 512, y: 512)
  c.scaleBy(x: factor, y: factor)
  c.translateBy(x: -512, y: -536)
  draw(c)
  c.restoreGState()
}

func drawIcon(_ c: CGContext) {
  drawBackground(c)
  scaled(c, 0.94, drawSymbol)
}

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
  .path
let ios = "\(root)/ios/Runner/Assets.xcassets/AppIcon.appiconset"
let res = "\(root)/android/app/src/main/res"

for (points, scales) in [
  (20.0, [1, 2, 3]), (29, [1, 2, 3]), (40, [1, 2, 3]), (60, [2, 3]), (76, [1, 2]), (83.5, [2]),
  (1024, [1]),
] {
  for scale in scales {
    let name = points == 83.5 ? "83.5" : "\(Int(points))"
    render(
      "\(ios)/Icon-App-\(name)x\(name)@\(scale)x.png", Int(points * Double(scale)), opaque: true,
      drawIcon)
  }
}

for (density, factor) in [
  ("mdpi", 1.0), ("hdpi", 1.5), ("xhdpi", 2.0), ("xxhdpi", 3.0), ("xxxhdpi", 4.0),
] {
  let folder = "\(res)/mipmap-\(density)"
  render("\(folder)/ic_launcher.png", Int(48 * factor)) { c in
    c.addPath(
      CGPath(
        roundedRect: CGRect(x: 43, y: 43, width: 938, height: 938), cornerWidth: 210,
        cornerHeight: 210, transform: nil))
    c.clip()
    drawIcon(c)
  }
  let layer = Int(108 * factor)
  render("\(folder)/ic_launcher_background.png", layer, opaque: true, drawBackground)
  render("\(folder)/ic_launcher_foreground.png", layer) { scaled($0, 0.66, drawSymbol) }
  render("\(folder)/ic_launcher_monochrome.png", layer) { scaled($0, 0.66, drawMonochrome) }
}

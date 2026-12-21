import AppKit
import Foundation

let size: CGFloat = 1024
let image = NSImage(size: NSSize(width: size, height: size))
image.lockFocus()

guard let ctx = NSGraphicsContext.current?.cgContext else { exit(1) }
ctx.setFillColor(NSColor.clear.cgColor)
ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))

let rect = CGRect(x: 48, y: 48, width: 928, height: 928)
let path = CGPath(roundedRect: rect, cornerWidth: 246, cornerHeight: 246, transform: nil)
ctx.saveGState()
ctx.addPath(path)
ctx.clip()

let colors = [
    NSColor(calibratedRed: 0.612, green: 0.569, blue: 0.980, alpha: 1).cgColor,
    NSColor(calibratedRed: 0.459, green: 0.400, blue: 0.906, alpha: 1).cgColor,
    NSColor(calibratedRed: 0.294, green: 0.247, blue: 0.714, alpha: 1).cgColor
] as CFArray
let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.47, 1])!
ctx.drawLinearGradient(gradient, start: CGPoint(x: 146, y: 924), end: CGPoint(x: 874, y: 94), options: [])

ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.2).cgColor)
ctx.setLineWidth(6)
ctx.saveGState()
ctx.translateBy(x: 512, y: 512)
ctx.rotate(by: -24 * .pi / 180)
ctx.strokeEllipse(in: CGRect(x: -311, y: -153, width: 622, height: 306))
ctx.restoreGState()

ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.18).cgColor)
ctx.saveGState()
ctx.translateBy(x: 512, y: 512)
ctx.rotate(by: 47 * .pi / 180)
ctx.strokeEllipse(in: CGRect(x: -246, y: -201, width: 492, height: 402))
ctx.restoreGState()

ctx.setFillColor(NSColor.white.withAlphaComponent(0.12).cgColor)
ctx.fillEllipse(in: CGRect(x: 422, y: 422, width: 180, height: 180))
ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.58).cgColor)
ctx.setLineWidth(5)
ctx.strokeEllipse(in: CGRect(x: 422, y: 422, width: 180, height: 180))

ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.92).cgColor)
ctx.setLineWidth(18)
ctx.setLineCap(.round)
ctx.addArc(center: CGPoint(x: 512, y: 512), radius: 48, startAngle: 0.7, endAngle: 3.6, clockwise: false)
ctx.strokePath()
ctx.move(to: CGPoint(x: 562, y: 559))
ctx.addLine(to: CGPoint(x: 556, y: 524))
ctx.move(to: CGPoint(x: 562, y: 559))
ctx.addLine(to: CGPoint(x: 528, y: 553))
ctx.strokePath()

func plusBox(_ rect: CGRect) {
    let box = CGPath(roundedRect: rect, cornerWidth: 24, cornerHeight: 24, transform: nil)
    ctx.setFillColor(NSColor.white.withAlphaComponent(0.16).cgColor)
    ctx.addPath(box)
    ctx.fillPath()
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.5).cgColor)
    ctx.setLineWidth(5)
    ctx.addPath(box)
    ctx.strokePath()
    ctx.setStrokeColor(NSColor.white.cgColor)
    ctx.setLineWidth(7)
    ctx.move(to: CGPoint(x: rect.midX - 16, y: rect.midY))
    ctx.addLine(to: CGPoint(x: rect.midX + 16, y: rect.midY))
    ctx.move(to: CGPoint(x: rect.midX, y: rect.midY - 16))
    ctx.addLine(to: CGPoint(x: rect.midX, y: rect.midY + 16))
    ctx.strokePath()
}

plusBox(CGRect(x: 752, y: 752, width: 88, height: 88))
plusBox(CGRect(x: 168, y: 204, width: 88, height: 88))
ctx.restoreGState()

image.unlockFocus()

guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:]) else { exit(2) }

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.png"
try png.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")

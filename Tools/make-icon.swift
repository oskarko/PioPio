// Builds the PíoPío app icon from the square artwork in docs/icon-source.png.
// Fits it into the standard macOS icon tile (824 px rounded square, 100 px margin, soft shadow)
// and writes docs/icon.png (1024 px) and Resources/AppIcon.icns.
// Usage (from the repo root): swift Tools/make-icon.swift
import AppKit
import CoreGraphics

let S: CGFloat = 1024
let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
guard let source = NSImage(contentsOf: root.appendingPathComponent("docs/icon-source.png"))?
        .cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fatalError("docs/icon-source.png not found")
}

let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: Int(S), height: Int(S), bitsPerComponent: 8, bytesPerRow: 0,
                    space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.interpolationQuality = .high

let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
let tilePath = CGPath(roundedRect: tile, cornerWidth: 186, cornerHeight: 186, transform: nil)

// Drop shadow under the tile
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: CGColor(gray: 0, alpha: 0.3))
ctx.addPath(tilePath); ctx.setFillColor(CGColor(srgbRed: 0.96, green: 0.55, blue: 0.2, alpha: 1)); ctx.fillPath()
ctx.restoreGState()

// Artwork clipped to the tile
ctx.saveGState()
ctx.addPath(tilePath); ctx.clip()
ctx.draw(source, in: tile)
ctx.restoreGState()

// Subtle inner rim highlight
ctx.addPath(CGPath(roundedRect: tile.insetBy(dx: 3, dy: 3), cornerWidth: 183, cornerHeight: 183, transform: nil))
ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.25)); ctx.setLineWidth(6); ctx.strokePath()

let image = ctx.makeImage()!
try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
    .write(to: root.appendingPathComponent("docs/icon.png"))

let iconset = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = base * scale
        let small = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0,
                              space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        small.interpolationQuality = .high
        small.draw(image, in: CGRect(x: 0, y: 0, width: px, height: px))
        let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        try NSBitmapImageRep(cgImage: small.makeImage()!).representation(using: .png, properties: [:])!
            .write(to: iconset.appendingPathComponent(name))
    }
}
let task = Process()
task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
task.arguments = ["-c", "icns", iconset.path, "-o", root.appendingPathComponent("Resources/AppIcon.icns").path]
try task.run(); task.waitUntilExit()
print(task.terminationStatus == 0 ? "Icon written: docs/icon.png, Resources/AppIcon.icns" : "iconutil failed")

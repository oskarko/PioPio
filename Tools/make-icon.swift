// Draws the PíoPío app icon with Core Graphics and writes:
//   docs/icon.png (1024 px) and Resources/AppIcon.icns
// Usage (from the repo root): swift Tools/make-icon.swift
import AppKit
import CoreGraphics

let S: CGFloat = 1024
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: Int(S), height: Int(S), bitsPerComponent: 8, bytesPerRow: 0,
                    space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}
func gradient(_ colors: [UInt32], _ locs: [CGFloat]) -> CGGradient {
    CGGradient(colorsSpace: cs, colors: colors.map { rgb($0) } as CFArray, locations: locs)!
}
func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
    CGRect(x: cx - w / 2, y: cy - h / 2, width: w, height: h)
}
func withState(_ body: () -> Void) { ctx.saveGState(); body(); ctx.restoreGState() }

// MARK: Background tile (macOS grid: 824 px tile, 100 px margin)
let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
let tilePath = CGPath(roundedRect: tile, cornerWidth: 186, cornerHeight: 186, transform: nil)

withState { // drop shadow of the tile
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: rgb(0x000000, 0.28))
    ctx.addPath(tilePath); ctx.setFillColor(rgb(0xFFE3B8)); ctx.fillPath()
}
withState { // dawn sky
    ctx.addPath(tilePath); ctx.clip()
    ctx.drawLinearGradient(gradient([0x9FD3F5, 0xCDE6F2, 0xFFE0B5, 0xFFC48A], [0, 0.45, 0.72, 1]),
                           start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
    // rising sun glow behind the egg
    ctx.drawRadialGradient(gradient([0xFFF4C2, 0xFFD27A], [0, 1]),
                           startCenter: CGPoint(x: 512, y: 300), startRadius: 0,
                           endCenter: CGPoint(x: 512, y: 300), endRadius: 330, options: [])
    // sun rays
    ctx.setStrokeColor(rgb(0xFFF1C9, 0.55)); ctx.setLineWidth(14); ctx.setLineCap(.round)
    for i in 0..<9 {
        let a = CGFloat.pi * (0.1 + 0.8 * CGFloat(i) / 8)
        ctx.move(to: CGPoint(x: 512 + cos(a) * 360, y: 300 + sin(a) * 360))
        ctx.addLine(to: CGPoint(x: 512 + cos(a) * 420, y: 300 + sin(a) * 420))
    }
    ctx.strokePath()
    // grass hill
    let hill = CGMutablePath()
    hill.move(to: CGPoint(x: 100, y: 250))
    hill.addCurve(to: CGPoint(x: 924, y: 240), control1: CGPoint(x: 330, y: 300), control2: CGPoint(x: 700, y: 290))
    hill.addLine(to: CGPoint(x: 924, y: 100)); hill.addLine(to: CGPoint(x: 100, y: 100)); hill.closeSubpath()
    ctx.addPath(hill); ctx.clip()
    ctx.drawLinearGradient(gradient([0x9BD36A, 0x5FA844], [0, 1]),
                           start: CGPoint(x: 512, y: 300), end: CGPoint(x: 512, y: 100), options: [])
}
// inner rim highlight
withState {
    ctx.addPath(CGPath(roundedRect: tile.insetBy(dx: 3, dy: 3), cornerWidth: 183, cornerHeight: 183, transform: nil))
    ctx.setStrokeColor(rgb(0xFFFFFF, 0.35)); ctx.setLineWidth(6); ctx.strokePath()
}

// MARK: Egg geometry
let egg = ellipse(512, 410, 450, 560)           // full egg
let crackXs: [CGFloat] = stride(from: 270, through: 754, by: 44).map { $0 }
func crackPath(base: CGFloat, amp: CGFloat) -> [CGPoint] {
    crackXs.enumerated().map { i, x in CGPoint(x: x, y: base + (i % 2 == 0 ? amp : -amp) + (i % 3 == 0 ? 6 : 0)) }
}
let crack = crackPath(base: 455, amp: 26)

// ground shadow
withState {
    ctx.setShadow(offset: .zero, blur: 30, color: rgb(0x2E5E1F, 0.45))
    ctx.setFillColor(rgb(0x3F7A2E, 0.35))
    ctx.fillEllipse(in: ellipse(512, 150, 400, 56))
}

// MARK: Chick (drawn before the front shell so the shell hides its lower half)
let headC = CGPoint(x: 512, y: 560), headR: CGFloat = 178
withState {
    ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 18, color: rgb(0xC27A00, 0.35))
    ctx.addEllipse(in: ellipse(headC.x, headC.y, headR * 2, headR * 2)); ctx.clip()
    ctx.drawRadialGradient(gradient([0xFFF27A, 0xFFD93B, 0xF5B300], [0, 0.6, 1]),
                           startCenter: CGPoint(x: 470, y: 640), startRadius: 0,
                           endCenter: headC, endRadius: headR, options: [.drawsAfterEndLocation])
    // fluffy feather texture
    ctx.setStrokeColor(rgb(0xFFFBD0, 0.5)); ctx.setLineWidth(5); ctx.setLineCap(.round)
    for (x, y) in [(430, 690), (470, 705), (560, 700), (600, 680), (410, 640), (620, 640)] as [(CGFloat, CGFloat)] {
        ctx.move(to: CGPoint(x: x, y: y)); ctx.addQuadCurve(to: CGPoint(x: x + 22, y: y + 4), control: CGPoint(x: x + 11, y: y + 14))
    }
    ctx.strokePath()
}
// wings peeking over the shell
for side in [-1.0, 1.0] as [CGFloat] {
    withState {
        ctx.translateBy(x: 512 + side * 175, y: 470); ctx.rotate(by: side * -0.55)
        ctx.addEllipse(in: ellipse(0, 0, 90, 150)); ctx.clip()
        ctx.drawLinearGradient(gradient([0xFFE45C, 0xF0A800], [0, 1]),
                               start: CGPoint(x: 0, y: 75), end: CGPoint(x: 0, y: -75), options: [])
        ctx.setStrokeColor(rgb(0xD99000, 0.6)); ctx.setLineWidth(5)
        for dy in [-10.0, 20.0] as [CGFloat] {
            ctx.move(to: CGPoint(x: -30, y: dy)); ctx.addQuadCurve(to: CGPoint(x: 30, y: dy - 20), control: CGPoint(x: 0, y: dy + 10))
        }
        ctx.strokePath()
    }
}
// cheeks
ctx.setFillColor(rgb(0xFF8A80, 0.55))
ctx.fillEllipse(in: ellipse(415, 545, 62, 38)); ctx.fillEllipse(in: ellipse(609, 545, 62, 38))
// eyes
for x in [445.0, 579.0] as [CGFloat] {
    ctx.setFillColor(rgb(0x2B1B12)); ctx.fillEllipse(in: ellipse(x, 598, 52, 60))
    ctx.setFillColor(rgb(0xFFFFFF)); ctx.fillEllipse(in: ellipse(x + 9, 612, 18, 20))
    ctx.setFillColor(rgb(0xFFFFFF, 0.8)); ctx.fillEllipse(in: ellipse(x - 10, 585, 8, 8))
}
// beak, open mid-chirp
withState {
    ctx.setShadow(offset: CGSize(width: 0, height: -3), blur: 6, color: rgb(0x8A3B00, 0.35))
    let upper = CGMutablePath()
    upper.move(to: CGPoint(x: 472, y: 560)); upper.addQuadCurve(to: CGPoint(x: 552, y: 560), control: CGPoint(x: 512, y: 600))
    upper.addLine(to: CGPoint(x: 512, y: 528)); upper.closeSubpath()
    ctx.addPath(upper); ctx.setFillColor(rgb(0xFF8C1A)); ctx.fillPath()
    let lower = CGMutablePath()
    lower.move(to: CGPoint(x: 484, y: 522)); lower.addLine(to: CGPoint(x: 540, y: 522)); lower.addLine(to: CGPoint(x: 512, y: 494)); lower.closeSubpath()
    ctx.addPath(lower); ctx.setFillColor(rgb(0xE86A00)); ctx.fillPath()
    ctx.setFillColor(rgb(0xB4400F)); ctx.fillEllipse(in: ellipse(512, 525, 34, 9))   // open mouth
}

// MARK: Front (lower) shell
func shellFill(_ path: CGPath, lightAt: CGPoint) {
    withState {
        ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 20, color: rgb(0x7A5A2A, 0.35))
        ctx.addPath(path); ctx.setFillColor(rgb(0xF4EBDA)); ctx.fillPath()
    }
    withState {
        ctx.addPath(path); ctx.clip()
        ctx.drawRadialGradient(gradient([0xFFFFFF, 0xF7F0E2, 0xE2D3B6], [0, 0.55, 1]),
                               startCenter: lightAt, startRadius: 0, endCenter: lightAt, endRadius: 360,
                               options: [.drawsAfterEndLocation])
        // speckles
        ctx.setFillColor(rgb(0xC9A97A, 0.55))
        for (x, y, r) in [(380, 330, 9), (430, 250, 6), (600, 300, 10), (650, 380, 6), (520, 220, 7), (470, 380, 5),
                          (560, 400, 6), (690, 270, 5), (340, 400, 6), (560, 760, 7), (610, 800, 5), (520, 820, 6)] as [(CGFloat, CGFloat, CGFloat)] {
            ctx.fillEllipse(in: ellipse(x, y, r * 2, r * 1.6))
        }
    }
    withState { ctx.addPath(path); ctx.setStrokeColor(rgb(0xCDB68E)); ctx.setLineWidth(6); ctx.setLineJoin(.round); ctx.strokePath() }
}
let lowerShell = CGMutablePath()
lowerShell.move(to: CGPoint(x: 150, y: 455)); crack.forEach { lowerShell.addLine(to: $0) }
lowerShell.addLine(to: CGPoint(x: 870, y: 455)); lowerShell.addLine(to: CGPoint(x: 870, y: 100)); lowerShell.addLine(to: CGPoint(x: 150, y: 100))
lowerShell.closeSubpath()
let eggPath = CGPath(ellipseIn: egg, transform: nil)
// intersect: clip to egg, fill area under crack
let lowerShape = CGMutablePath()
withState {} // (CG has no boolean ops; draw via clipping instead)
withState {
    ctx.addPath(eggPath); ctx.clip()
    shellFill(lowerShell, lightAt: CGPoint(x: 440, y: 380))
}
// shell rim (thickness at the crack edge)
withState {
    ctx.addPath(eggPath); ctx.clip()
    let rim = CGMutablePath(); rim.move(to: crack[0]); crack.dropFirst().forEach { rim.addLine(to: $0) }
    ctx.addPath(rim); ctx.setStrokeColor(rgb(0xFFFFFF)); ctx.setLineWidth(12); ctx.setLineJoin(.round); ctx.strokePath()
    ctx.addPath(rim.copy(using: [CGAffineTransform(translationX: 0, y: -8)])!)
    ctx.setStrokeColor(rgb(0xD8C29C, 0.9)); ctx.setLineWidth(4); ctx.strokePath()
}
// hairline cracks on the front shell
withState {
    ctx.addPath(eggPath); ctx.clip()
    ctx.setStrokeColor(rgb(0xB89A6A, 0.8)); ctx.setLineWidth(4); ctx.setLineJoin(.round); ctx.setLineCap(.round)
    ctx.move(to: crack[8]); ctx.addLine(to: CGPoint(x: crack[8].x + 14, y: crack[8].y - 50)); ctx.addLine(to: CGPoint(x: crack[8].x - 4, y: crack[8].y - 85))
    ctx.move(to: crack[3]); ctx.addLine(to: CGPoint(x: crack[3].x - 10, y: crack[3].y - 40))
    ctx.strokePath()
}

// MARK: Little feather tuft growing from the head, peeking out beside the hat
withState {
    ctx.setLineCap(.round)
    for (start, ctrl, end) in [((440, 716), (418, 748), (402, 776)), ((456, 722), (446, 758), (444, 790))] as [((CGFloat, CGFloat), (CGFloat, CGFloat), (CGFloat, CGFloat))] {
        ctx.move(to: CGPoint(x: start.0, y: start.1))
        ctx.addQuadCurve(to: CGPoint(x: end.0, y: end.1), control: CGPoint(x: ctrl.0, y: ctrl.1))
    }
    let tuft = ctx.path!
    ctx.setStrokeColor(rgb(0xE6A100)); ctx.setLineWidth(18); ctx.strokePath()
    ctx.addPath(tuft); ctx.setStrokeColor(rgb(0xFFD93B)); ctx.setLineWidth(10); ctx.strokePath()
}

// MARK: Top shell worn as a hat
withState {
    ctx.translateBy(x: 540, y: 735); ctx.rotate(by: -0.28)
    let hatEgg = CGPath(ellipseIn: ellipse(0, -40, 300, 330), transform: nil)
    let hatTop = CGMutablePath()
    let hatCrack = stride(from: -170.0, through: 170.0, by: 34.0).enumerated().map { i, x in
        CGPoint(x: CGFloat(x), y: (i % 2 == 0 ? 18 : -18))
    }
    hatTop.move(to: CGPoint(x: -200, y: 0)); hatCrack.forEach { hatTop.addLine(to: $0) }
    hatTop.addLine(to: CGPoint(x: 200, y: 0)); hatTop.addLine(to: CGPoint(x: 200, y: 200)); hatTop.addLine(to: CGPoint(x: -200, y: 200))
    hatTop.closeSubpath()
    ctx.addPath(hatEgg); ctx.clip()
    shellFill(hatTop, lightAt: CGPoint(x: -50, y: 90))
    // inner side of the shell visible under the rim
    let inner = CGMutablePath(); inner.move(to: hatCrack[0]); hatCrack.dropFirst().forEach { inner.addLine(to: $0) }
    ctx.addPath(inner); ctx.setStrokeColor(rgb(0xFFFFFF)); ctx.setLineWidth(10); ctx.setLineJoin(.round); ctx.strokePath()
}

// MARK: Export
let image = ctx.makeImage()!
let rep = NSBitmapImageRep(cgImage: image)
let png = rep.representation(using: .png, properties: [:])!
let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
try png.write(to: root.appendingPathComponent("docs/icon.png"))

let iconset = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = base * scale
        let small = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                                     samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                     colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        let g = NSGraphicsContext(bitmapImageRep: small)!
        g.imageInterpolation = .high
        NSGraphicsContext.current = g
        NSImage(cgImage: image, size: NSSize(width: S, height: S)).draw(in: NSRect(x: 0, y: 0, width: px, height: px))
        NSGraphicsContext.restoreGraphicsState()
        let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        try small.representation(using: .png, properties: [:])!.write(to: iconset.appendingPathComponent(name))
    }
}
let task = Process()
task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
task.arguments = ["-c", "icns", iconset.path, "-o", root.appendingPathComponent("Resources/AppIcon.icns").path]
try task.run(); task.waitUntilExit()
print(task.terminationStatus == 0 ? "Icon written: docs/icon.png, Resources/AppIcon.icns" : "iconutil failed")

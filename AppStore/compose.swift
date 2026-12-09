// Builds the App Store screenshots (6.9", 1320×2868) from the raw
// simulator captures in AppStore/raw.
//
//   swift AppStore/compose.swift
//
// Paper background, a small label and a serif headline, then the screen.
// Written without an alpha channel: App Store Connect rejects transparency.

import AppKit
import ImageIO
import UniformTypeIdentifiers

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let W = 1320.0, H = 2868.0

func hex(_ v: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
            blue: CGFloat(v & 0xFF) / 255, alpha: a)
}
let paper = hex(0xF6F2E9), ink = hex(0x241F18), inkSecondary = hex(0x74695A)

func serif(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    let desc = base.fontDescriptor.withDesign(.serif) ?? base.fontDescriptor
    return NSFont(descriptor: desc, size: size) ?? base
}

struct Page {
    let file: String
    let label: String
    let headline: String
}

let pages = [
    Page(file: "1-today", label: "TODAY", headline: "Just today,\non one page."),
    Page(file: "2-week", label: "WEEK", headline: "The whole week\non one spread."),
    Page(file: "3-month", label: "MONTH", headline: "A month you can\ntake in at a glance."),
    Page(file: "4-mandala", label: "VISION", headline: "Big dreams,\nbroken into habits."),
    Page(file: "5-review", label: "WEEKLY REVIEW", headline: "Five quiet minutes\nevery Sunday."),
]

for (index, page) in pages.enumerated() {
    guard let shot = NSImage(contentsOf: root.appendingPathComponent("raw/\(page.file).png")) else {
        print("missing raw/\(page.file).png"); continue
    }

    let ctx = CGContext(data: nil, width: Int(W), height: Int(H), bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)

    paper.setFill()
    NSRect(x: 0, y: 0, width: W, height: H).fill()

    // Label and headline, centered. AppKit's origin is bottom-left.
    let center = NSMutableParagraphStyle()
    center.alignment = .center
    let label = NSAttributedString(string: page.label, attributes: [
        .font: NSFont.systemFont(ofSize: 34, weight: .semibold),
        .foregroundColor: inkSecondary,
        .kern: 6,
        .paragraphStyle: center,
    ])
    label.draw(in: NSRect(x: 0, y: H - 250, width: W, height: 50))

    let headStyle = NSMutableParagraphStyle()
    headStyle.alignment = .center
    headStyle.lineHeightMultiple = 1.02
    let headline = NSAttributedString(string: page.headline, attributes: [
        .font: serif(96, .medium),
        .foregroundColor: ink,
        .kern: -1.2,
        .paragraphStyle: headStyle,
    ])
    headline.draw(in: NSRect(x: 60, y: H - 540, width: W - 120, height: 270))

    // The screen: scaled down, rounded like the display, hairline border.
    let sw = 1000.0, sh = sw * 2868 / 1320
    let frame = NSRect(x: (W - sw) / 2, y: 96, width: sw, height: sh)
    let radius = 96.0
    let outline = NSBezierPath(roundedRect: frame, xRadius: radius, yRadius: radius)

    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = hex(0x241F18, 0.10)
    shadow.shadowBlurRadius = 60
    shadow.shadowOffset = NSSize(width: 0, height: -16)
    shadow.set()
    paper.setFill()
    outline.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGraphicsContext.saveGraphicsState()
    outline.addClip()
    shot.draw(in: frame)
    NSGraphicsContext.restoreGraphicsState()

    hex(0x241F18, 0.14).setStroke()
    outline.lineWidth = 2
    outline.stroke()

    NSGraphicsContext.restoreGraphicsState()

    let out = root.appendingPathComponent(String(format: "%02d-%@.png", index + 1, page.file.split(separator: "-").last.map(String.init) ?? page.file))
    let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
    CGImageDestinationFinalize(dest)
    print(out.lastPathComponent)
}

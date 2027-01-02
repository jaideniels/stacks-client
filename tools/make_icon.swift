// Draws the Stacks app icon: a minimal stack of cards.
//
//   swift tools/make_icon.swift <variant> <output.png>
//
// Variants: indigo, coral, ink. Output is a 1024×1024 opaque PNG (iOS icons must not
// have transparency); Xcode generates the smaller sizes from it.
//
// The app uses "coral". To regenerate it:
//   swift tools/make_icon.swift coral stacks/Assets.xcassets/AppIcon.appiconset/AppIcon.png

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = 1024.0

struct RGB {
    let r, g, b: Double
    init(_ hex: UInt32) {
        r = Double((hex >> 16) & 0xFF) / 255
        g = Double((hex >> 8) & 0xFF) / 255
        b = Double(hex & 0xFF) / 255
    }
    func cg(_ alpha: Double = 1) -> CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: alpha) }
}

struct Card {
    let color: CGColor
    let width, height: Double
    let center: CGPoint   // in icon coordinates, origin bottom-left
    let angle: Double     // degrees, counter-clockwise
}

struct Style {
    let top, bottom: RGB  // background gradient
    let cards: [Card]     // back to front
    let accent: CGColor?  // a short "line of text" on the front card
    let shadow: Double
}

func style(_ name: String) -> Style? {
    let c = CGPoint(x: size / 2, y: size / 2)
    switch name {
    case "indigo":
        // Flat, straight stack: each card further back is narrower and higher.
        let w = 600.0, h = 380.0
        return Style(
            top: RGB(0x4F46E5), bottom: RGB(0x1E1B6B),
            cards: [
                Card(color: RGB(0xFFFFFF).cg(0.30), width: w - 140, height: h, center: CGPoint(x: c.x, y: c.y + 150), angle: 0),
                Card(color: RGB(0xFFFFFF).cg(0.60), width: w - 70, height: h, center: CGPoint(x: c.x, y: c.y + 75), angle: 0),
                Card(color: RGB(0xFFFFFF).cg(), width: w, height: h, center: CGPoint(x: c.x, y: c.y - 40), angle: 0),
            ],
            accent: RGB(0xFB7185).cg(), shadow: 0.35)
    case "coral":
        // Warm background, fanned cream cards. This is the app's icon.
        let w = 600.0, h = 415.0
        return Style(
            top: RGB(0xFF8A65), bottom: RGB(0xE8455A),
            cards: [
                Card(color: RGB(0xFFF1E6).cg(0.55), width: w, height: h, center: CGPoint(x: c.x - 23, y: c.y + 46), angle: 14),
                Card(color: RGB(0xFFF1E6).cg(0.80), width: w, height: h, center: CGPoint(x: c.x, y: c.y + 12), angle: 6),
                Card(color: RGB(0xFFFBF7).cg(), width: w, height: h, center: CGPoint(x: c.x + 12, y: c.y - 35), angle: -3),
            ],
            accent: RGB(0xE8455A).cg(), shadow: 0.28)
    case "ink":
        // Dark background, three bold coloured cards, straight and offset.
        let w = 540.0, h = 340.0
        return Style(
            top: RGB(0x1F2937), bottom: RGB(0x0B1120),
            cards: [
                Card(color: RGB(0x2DD4BF).cg(), width: w, height: h, center: CGPoint(x: c.x + 60, y: c.y + 110), angle: 0),
                Card(color: RGB(0xFBBF24).cg(), width: w, height: h, center: CGPoint(x: c.x, y: c.y + 20), angle: 0),
                Card(color: RGB(0xFB7185).cg(), width: w, height: h, center: CGPoint(x: c.x - 60, y: c.y - 70), angle: 0),
            ],
            accent: nil, shadow: 0.45)
    default:
        return nil
    }
}

func render(_ s: Style) -> CGImage {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: Int(size), height: Int(size), bitsPerComponent: 8, bytesPerRow: 0,
                        space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

    // Background: vertical gradient, full bleed (iOS applies the rounded mask itself).
    let gradient = CGGradient(colorsSpace: space, colors: [s.top.cg(), s.bottom.cg()] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: size), end: CGPoint(x: 0, y: 0), options: [])

    for (i, card) in s.cards.enumerated() {
        ctx.saveGState()
        ctx.translateBy(x: card.center.x, y: card.center.y)
        ctx.rotate(by: card.angle * .pi / 180)
        let rect = CGRect(x: -card.width / 2, y: -card.height / 2, width: card.width, height: card.height)
        let path = CGPath(roundedRect: rect, cornerWidth: card.height * 0.13, cornerHeight: card.height * 0.13, transform: nil)

        // Soft shadow under each card, so the stack reads as layered.
        ctx.setShadow(offset: CGSize(width: 0, height: -card.height * 0.05), blur: card.height * 0.11, color: CGColor(gray: 0, alpha: s.shadow))
        ctx.addPath(path)
        ctx.setFillColor(card.color)
        ctx.fillPath()
        ctx.setShadow(offset: .zero, blur: 0, color: nil)

        // The front card gets a short accent line, like the start of a word.
        if i == s.cards.count - 1, let accent = s.accent {
            let lh = card.height * 0.078
            let line = CGRect(x: rect.minX + card.height * 0.18, y: rect.midY - lh / 2, width: card.width * 0.38, height: lh)
            ctx.addPath(CGPath(roundedRect: line, cornerWidth: lh / 2, cornerHeight: lh / 2, transform: nil))
            ctx.setFillColor(accent)
            ctx.fillPath()
        }
        ctx.restoreGState()
    }
    return ctx.makeImage()!
}

let args = CommandLine.arguments
guard args.count == 3, let s = style(args[1]) else {
    FileHandle.standardError.write("usage: swift make_icon.swift <indigo|coral|ink> <output.png>\n".data(using: .utf8)!)
    exit(2)
}
let url = URL(fileURLWithPath: args[2])
let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, render(s), nil)
guard CGImageDestinationFinalize(dest) else { exit(1) }
print("wrote", url.path)

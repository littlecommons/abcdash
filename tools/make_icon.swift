// Draws the app icon and the leaderboard images. Run from the repo root: swift tools/make_icon.swift
import AppKit

func color(_ hex: Int) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
}

func draw(_ text: String, background: Int, key: Int, keySide: Int, ink: Int, to path: String) throws {
    let context = CGContext(
        data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    )!
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    color(background).setFill()
    NSRect(x: 0, y: 0, width: 1024, height: 1024).fill()
    color(keySide).setFill()
    NSBezierPath(roundedRect: NSRect(x: 182, y: 158, width: 660, height: 660), xRadius: 150, yRadius: 150).fill()
    color(key).setFill()
    NSBezierPath(roundedRect: NSRect(x: 182, y: 206, width: 660, height: 660), xRadius: 150, yRadius: 150).fill()

    var size: CGFloat = 400
    var string = NSAttributedString()
    repeat {
        let base = NSFont.systemFont(ofSize: size, weight: .heavy)
        let font = NSFont(descriptor: base.fontDescriptor.withDesign(.rounded)!, size: size)!
        string = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color(ink), .kern: -size * 0.02])
        size -= 10
    } while string.size().width > 540
    // Centre the drawn letters, not the font's line box.
    let line = CTLineCreateWithAttributedString(string)
    let box = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
    context.textPosition = CGPoint(x: 512 - box.midX, y: 536 - box.midY)
    CTLineDraw(line, context)
    let image = NSBitmapImageRep(cgImage: context.makeImage()!)
    try image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

let icons = "App/Assets.xcassets/AppIcon.appiconset"
try draw("az", background: 0xE2470F, key: 0xFFFFFF, keySide: 0xF6C3AE, ink: 0x14171C, to: "\(icons)/AppIcon.png")
try draw("az", background: 0x14171C, key: 0xFF7A45, keySide: 0xB34A20, ink: 0x1A0B04, to: "\(icons)/AppIcon-dark.png")
try draw("abc", background: 0xE2470F, key: 0xFFFFFF, keySide: 0xF6C3AE, ink: 0x14171C, to: "AppStore/leaderboard-no-spaces.png")
try draw("a b c", background: 0x14171C, key: 0xFFFFFF, keySide: 0xC9CCD3, ink: 0x14171C, to: "AppStore/leaderboard-spaces.png")

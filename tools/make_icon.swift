// Draws the app icons, their previews in the app and the leaderboard images.
// Run from the repo root: swift tools/make_icon.swift
import AppKit
import SwiftUI

let espresso = 0x241712, cream = 0xF6E7CF, chili = 0xE8481F, ochre = 0xE6A23A, rust = 0xA63A1C
/// Behind the letters, from front to back.
let layers = [rust, chili, ochre]

extension Color {
    init(_ hex: Int) {
        self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
}

struct Word: View {
    var text = "abc"
    let size: CGFloat
    let color: Int

    var body: some View {
        Text(text)
            .font(.system(size: size, weight: .black).width(.condensed))
            .kerning(-10)
            .foregroundStyle(Color(color))
            .fixedSize()
            .frame(width: 1024, height: 1024)
            .transformEffect(.init(a: 1, b: 0, c: -0.2, d: 1, tx: 0.2 * 512, ty: 0)) // leans right
    }
}

struct Slab: Shape {
    func path(in rect: CGRect) -> Path {
        let lean = rect.height * 0.2
        var path = Path()
        path.addLines([
            CGPoint(x: rect.minX + lean, y: rect.minY), CGPoint(x: rect.maxX + lean, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY),
        ])
        path.closeSubpath()
        return path
    }
}

/// Repeats a drawing behind itself, further left and down each time.
struct Trail<Mark: View>: View {
    let step: CGFloat
    let mark: (_ color: Int?) -> Mark

    var body: some View {
        ZStack {
            ForEach(Array(layers.enumerated().reversed()), id: \.offset) { index, color in
                let distance = step * CGFloat(index + 1)
                mark(color).offset(x: -distance, y: distance * 0.55)
            }
            mark(nil)
        }
    }
}

/// The main icon. The dash is a typing cursor.
struct Cursor: View {
    let back, ink: Int

    var body: some View {
        ZStack {
            Color(back)
            Trail(step: 32) { color in
                ZStack {
                    Word(size: 410, color: color ?? ink).offset(x: -44, y: -34)
                    Slab().fill(Color(color ?? ink)).frame(width: 150, height: 74).offset(x: 312, y: 75)
                }
            }
        }
    }
}

struct Retro: View {
    let back, ink: Int
    var text = "abc"
    var size: CGFloat = 540

    var body: some View {
        ZStack {
            Color(back)
            Trail(step: 44) { Word(text: text, size: size, color: $0 ?? ink).offset(x: 62, y: -70) }
            Slab().fill(Color(chili)).frame(width: 560, height: 72).offset(x: 20, y: 318)
        }
    }
}

struct Sliced: View {
    let back, ink, dash: Int

    var body: some View {
        ZStack {
            Color(back)
            slice(from: 0, to: 452, shift: 0)
            slice(from: 466, to: 566, shift: -44)
            slice(from: 580, to: 1024, shift: 14)
            Slab().fill(Color(dash)).frame(width: 690, height: 84).offset(x: -10, y: 285)
        }
    }

    private func slice(from top: CGFloat, to bottom: CGFloat, shift: CGFloat) -> some View {
        Word(size: 610, color: ink).offset(y: -50)
            .mask(alignment: .top) { Rectangle().frame(width: 1024, height: bottom - top).offset(y: top) }
            .offset(x: shift)
    }
}

@MainActor func save(_ view: some View, side: CGFloat = 1024, to path: String) throws {
    let renderer = ImageRenderer(content: view.frame(width: 1024, height: 1024).clipped().scaleEffect(side / 1024).frame(width: side, height: side))
    renderer.scale = 1
    // The App Store doesn't accept icons with transparency.
    renderer.isOpaque = true
    let png = NSBitmapImageRep(cgImage: renderer.cgImage!).representation(using: .png, properties: [:])!
    try png.write(to: URL(fileURLWithPath: path))
}

func writeContents(_ images: [[String: Any]], to folder: String) throws {
    let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
    let json = try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
    try json.write(to: URL(fileURLWithPath: "\(folder)/Contents.json"))
}

/// One app icon and the small picture of it for the icon picker. Without a dark version, the same
/// drawing is used in dark mode, so iOS doesn't recolour it.
@MainActor func saveIcon(_ name: String, _ light: some View, dark: (some View)? = Never?.none) throws {
    let assets = "App/Assets.xcassets", darkMode = [["appearance": "luminosity", "value": "dark"]]
    for (folder, side) in [("\(name).appiconset", 1024.0), ("\(name)Preview.imageset", 240.0)] {
        let path = "\(assets)/\(folder)", isIcon = side == 1024
        try FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true)
        try save(light, side: side, to: "\(path)/\(name).png")
        if let dark { try save(dark, side: side, to: "\(path)/\(name)-dark.png") }
        let kind: [String: Any] = isIcon ? ["idiom": "universal", "platform": "ios", "size": "1024x1024"] : ["idiom": "universal", "scale": "3x"]
        var images = [kind.merging(["filename": "\(name).png"]) { $1 }]
        if isIcon || dark != nil {
            let file = dark == nil ? "\(name).png" : "\(name)-dark.png"
            images.append(kind.merging(["filename": file, "appearances": darkMode]) { $1 })
        }
        try writeContents(images, to: path)
    }
}

try MainActor.assumeIsolated {
    try saveIcon("AppIcon", Cursor(back: cream, ink: espresso), dark: Cursor(back: espresso, ink: cream))
    try saveIcon("RetroDark", Retro(back: espresso, ink: cream))
    try saveIcon("RetroLight", Retro(back: cream, ink: espresso))
    try saveIcon("SlicedDark", Sliced(back: espresso, ink: cream, dash: chili))
    try saveIcon("SlicedLight", Sliced(back: cream, ink: rust, dash: espresso))
    try save(Retro(back: cream, ink: espresso), to: "AppStore/leaderboard-no-spaces.png")
    try save(Retro(back: espresso, ink: cream, text: "a  b  c", size: 390), to: "AppStore/leaderboard-spaces.png")
}

import AppKit
import CoreText
import SwiftUI

/// Colours and type taken from Nido's own design system (Figma "Nido Final UXUI").
enum Theme {
    static let ink = Color(hex: 0x1C1D1F)
    /// Text on the light cards: a dark grey rather than black (7.4:1 on mint, 5.9:1 on lavender).
    static let text = Color(hex: 0x333336)
    /// Secondary text: solid, not faded, so it still passes AA (≥ 4.5:1 on every card colour).
    static let textSecondary = Color(hex: 0x44444A)
    /// Help text inside fields: a little lighter than what you type, still ≥ 4.5:1 on the light fields.
    static let placeholder = Color(hex: 0x58585E)
    static let grey = Color(hex: 0x5C5B66)
    static let lavender = Color(hex: 0xBDA2DC)
    static let sand = Color(hex: 0xF0CAA0)
    static let mint = Color(hex: 0x97CEC3)
    static let beak = Color(hex: 0xE9A76F)

    // Card grounds: Nido's palette, muted so they sit quietly on black.
    static let cardTasks = Color(hex: 0xA9CFC4)
    static let cardFocus = Color(hex: 0xB9ABD9)
    static let cardNote = Color(hex: 0xE8CFA9)
    static let cardCalendar = Color(hex: 0xB4C4D6)

    static let brandGradient = LinearGradient(
        colors: [lavender, sand], startPoint: .topLeading, endPoint: .bottomTrailing)

    /// Bricolage Grotesque, Nido's text face.
    static func text(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font {
        .custom("Bricolage Grotesque", size: size).weight(weight)
    }

    /// Doto, the dot-matrix face Nido uses for figures and labels.
    static func dots(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .custom("Doto", size: size).weight(weight)
    }

    /// Registers the bundled fonts. In the .app they also load through ATSApplicationFontsPath.
    static func registerFonts() {
        var candidates: [URL] = []
        if let res = Bundle.main.resourceURL {
            candidates.append(res.appendingPathComponent("Fonts"))
        }
        // When run with `swift run`, look next to the sources.
        let source = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources/Fonts")
        candidates.append(source)
        for dir in candidates {
            guard let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
            else { continue }
            for url in files where url.pathExtension == "ttf" {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
            if !files.isEmpty { return }
        }
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity)
    }
}


extension View {
    /// Help text for a field, drawn by Nido in a dark grey that reads on the light fields
    /// (macOS draws its own placeholder near-white in the dark notch and ignores colour on it).
    func nidoPlaceholder(_ text: String, show: Bool, font: Font) -> some View {
        overlay(alignment: .leading) {
            if show {
                Text(text).font(font).foregroundStyle(Theme.placeholder)
                    .lineLimit(1)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// How the open notch looks: «negro» (solid, the default) or «cristal» (the desktop shows through, blurred).
enum NidoLook: String { case black = "negro", glass = "cristal" }

/// The desktop behind the panel, blurred, like macOS's own HUDs.
struct BehindBlur: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = material
        v.blendingMode = .behindWindow
        v.state = .active
        v.isEmphasized = false
        return v
    }
    func updateNSView(_ v: NSVisualEffectView, context: Context) { v.material = material }
}

/// Every button in Nido: it sinks a little when pressed and springs back (still if the Mac
/// asks to reduce motion).
struct NidoPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let reduce = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        return configuration.label
            .scaleEffect(configuration.isPressed && !reduce ? 0.93 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.55), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == NidoPressStyle {
    static var nido: NidoPressStyle { NidoPressStyle() }
}

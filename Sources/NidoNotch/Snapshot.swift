import AppKit
import SwiftUI
import ThinkingOrbsKit

/// Legacy isolated artwork helpers. App-state captures use DesignPreview exclusively.
@MainActor
enum Snapshot {
    static func runIfRequested() -> Bool {
        guard CommandLine.arguments.contains("--snapshot") else { return false }
        // The old command loaded the live store and activated Awake. Keep the name as a
        // non-mutating error so scripts cannot accidentally trigger that behaviour again.
        fputs("--snapshot is retired. Use --design-preview <output-folder>.\n", stderr)
        return true
    }

    /// All orb options side by side, frozen at one instant.
    static func renderOrbGallery(to url: URL) {
        let gallery = VStack(alignment: .leading, spacing: 28) {
            ForEach([OrbTint.nido, OrbTint.white], id: \.self) { tint in
                HStack(spacing: 22) {
                    ForEach(OrbStyle.allCases) { style in
                        VStack(spacing: 10) {
                            OrbView(style: style, tint: tint, level: 0, listening: true, saving: false)
                                .frame(width: 136, height: 136)
                            Text(style.name).font(Theme.text(15, .medium)).foregroundStyle(.white)
                        }
                    }
                }
            }
        }
        .padding(40)
        .background(Color(hex: 0x2A2733))
        .orbFrozenTime(2.4)
        let renderer = ImageRenderer(content: gallery)
        renderer.scale = 2
        if let image = renderer.nsImage, let tiff = image.tiffRepresentation,
           let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            try? png.write(to: url)
        }
    }

    /// The new orbs side by side, each in a Voz card: at rest and while listening.
    static func renderNewOrbs(to url: URL) {
        let styles: [OrbStyle] = [.composing, .bird, .pearl, .rings, .petals]
        func card(_ style: OrbStyle, listening: Bool) -> some View {
            CardBackground(color: Color(hex: 0x2A2733)) {
                VStack(spacing: 14) {
                    Spacer(minLength: 0)
                    OrbView(style: style, tint: .nido, level: listening ? 0.6 : 0, listening: listening, saving: false)
                        .frame(width: 166, height: 166)
                    Spacer(minLength: 0)
                    Text(listening ? "Te escucho…" : "Dímelo y yo lo ordeno.")
                        .font(Theme.text(13, .regular)).foregroundStyle(.white.opacity(0.55))
                        .padding(.bottom, 18)
                }
            }
            .frame(width: 230, height: 300)
        }
        let view = HStack(alignment: .top, spacing: 18) {
            ForEach(styles) { style in
                VStack(spacing: 12) {
                    Text(style == .composing ? "Ahora · Compone" : style.name)
                        .font(Theme.text(18, .semibold)).foregroundStyle(.white)
                    card(style, listening: false)
                    card(style, listening: true)
                }
            }
        }
        .padding(36)
        .background(Color.black)
        let r = ImageRenderer(content: view)
        r.scale = 2
        if let image = r.nsImage, let tiff = image.tiffRepresentation,
           let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            try? png.write(to: url)
        }
    }

    /// Aura in its Voz card: at rest, and while talking (two voice levels), as in the app.
    static func renderAura(to url: URL) {
        func card(level: CGFloat, listening: Bool, bottom: String, timer: Bool) -> some View {
            let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
            return ZStack(alignment: .top) {
                AuraGround().clipShape(shape)
                GrainOverlay(shape: shape)
                Capsule().fill(Color.white.opacity(0.3)).frame(width: 32, height: 4).padding(.top, 8)
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    AuraOrb(level: level, listening: listening, size: 150).frame(width: 166, height: 166)
                    Spacer(minLength: 0)
                    Group {
                        if timer {
                            Text(bottom).font(Theme.text(14, .medium)).foregroundStyle(.white.opacity(0.95))
                                .lineLimit(2).multilineTextAlignment(.center)
                        } else {
                            Text(bottom).font(Theme.text(13, .regular)).foregroundStyle(.white.opacity(0.65))
                        }
                    }
                    .frame(height: 40)
                }
                .padding(CardMetrics.inset)
            }
            .frame(width: 230, height: 300)
        }
        let view = HStack(spacing: 18) {
            card(level: 0, listening: false, bottom: "Dímelo y yo lo ordeno.", timer: false)
            card(level: 0.15, listening: true, bottom: "Mañana a las diez tengo", timer: true)
            card(level: 0.45, listening: true, bottom: "…tengo reunión con el equipo de diseño", timer: true)
        }
        .padding(36)
        .background(Color.black)
        let r = ImageRenderer(content: view)
        r.scale = 2
        if let image = r.nsImage, let tiff = image.tiffRepresentation,
           let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            try? png.write(to: url)
        }
    }

    /// The mirror icon at toolbar size and large, to check it reads as a mirror.
    static func renderMirrorIcon(to url: URL) {
        let view = HStack(spacing: 30) {
            HandMirrorIcon().foregroundStyle(.white).frame(width: 15, height: 21).frame(width: 44, height: 44)
                .background(Circle().fill(Color.white.opacity(0.12)))
            HandMirrorIcon().foregroundStyle(Theme.ink).frame(width: 15, height: 21).frame(width: 44, height: 44)
                .background(Circle().fill(Color.white))
            HandMirrorIcon().foregroundStyle(.white).frame(width: 64, height: 90)
        }
        .padding(30).background(Color.black)
        let r = ImageRenderer(content: view); r.scale = 3
        if let image = r.nsImage, let tiff = image.tiffRepresentation,
           let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            try? png.write(to: url)
        }
    }
}

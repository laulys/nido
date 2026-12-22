import AppKit
import SwiftUI

/// The application icon uses the same native character as the closed notch.
/// Keep its silhouette, eyes, colour and grain in BirdIcon rather than a second drawing.
struct NidoAppIcon: View {
    var fullBleed = false

    var body: some View {
        ZStack {
            let tile = RoundedRectangle(cornerRadius: fullBleed ? 0 : 184, style: .continuous)
            tile.fill(Theme.ink)
                .overlay(GrainOverlay(shape: tile, amount: 0.12))
                .frame(width: fullBleed ? 1024 : 824, height: fullBleed ? 1024 : 824)

            BirdIcon(size: 768, look: .zero)
                .offset(y: -8)
        }
        .frame(width: 1024, height: 1024)
        .transaction { $0.animation = nil; $0.disablesAnimations = true }
        .environment(\.colorScheme, .dark)
    }
}

/// Asset-only export. AppDelegate exits before creating the live store or notch controller.
@MainActor
enum AppIconExport {
    static func run() -> Int32 {
        let args = CommandLine.arguments
        guard let index = args.firstIndex(of: "--app-icon"), index + 1 < args.count,
              !args[index + 1].hasPrefix("--") else {
            fputs("Usage: NidoNotch --app-icon <output-folder>\n", stderr)
            return 64
        }
        let directory = URL(fileURLWithPath: args[index + 1], isDirectory: true)
        let iconset = directory.appendingPathComponent("Nido.iconset", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
            try write(NidoAppIcon(), pixels: 1024, to: directory.appendingPathComponent("nido-1024.png"))
            try write(NidoAppIcon(fullBleed: true), pixels: 1024,
                      to: directory.appendingPathComponent("nido-1024-fullbleed.png"))
            for size in [16, 32, 128, 256, 512] {
                for scale in [1, 2] {
                    let suffix = scale == 2 ? "@2x" : ""
                    try write(NidoAppIcon(), pixels: size * scale,
                              to: iconset.appendingPathComponent("icon_\(size)x\(size)\(suffix).png"))
                }
            }
            print("Exported Nido character: PNG originals and 10 macOS icon representations.")
            return 0
        } catch {
            fputs("App icon export failed: \(error)\n", stderr)
            return 1
        }
    }

    private static func write<V: View>(_ view: V, pixels: Int, to url: URL) throws {
        let renderer = ImageRenderer(content: view)
        renderer.proposedSize = ProposedViewSize(width: 1024, height: 1024)
        renderer.scale = CGFloat(pixels) / 1024
        renderer.isOpaque = false
        guard let cgImage = renderer.cgImage,
              let data = NSBitmapImageRep(cgImage: cgImage)
                .representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try data.write(to: url, options: .atomic)
    }
}

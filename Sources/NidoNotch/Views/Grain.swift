import AppKit
import SwiftUI

/// Fine film grain laid over the cards, like the paper texture in the reference.
/// One noise tile is made once and repeated.
enum Grain {
    /// 256 × 256 pixels of grey noise, drawn at 2× so each speck is one Retina pixel.
    static let tile: NSImage = {
        let side = 256
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        var rng = PreviewRandomNumberGenerator()
        for i in stride(from: 0, to: pixels.count, by: 4) {
            let v = UInt8.random(in: 0...255, using: &rng)
            pixels[i] = v; pixels[i + 1] = v; pixels[i + 2] = v; pixels[i + 3] = 255
        }
        let space = CGColorSpaceCreateDeviceRGB()
        let ctx = CGContext(data: &pixels, width: side, height: side, bitsPerComponent: 8,
                            bytesPerRow: side * 4, space: space,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let image = NSImage(cgImage: ctx.makeImage()!, size: NSSize(width: side / 2, height: side / 2))
        return image
    }()
}

/// Adds the grain on top of a shape's fill.
struct GrainOverlay<S: Shape>: View {
    var shape: S
    var amount: Double = 0.27
    /// Overlay suits the light cards; on dark grounds «screen» lets the specks show.
    var blend: BlendMode = .overlay

    var body: some View {
        Image(nsImage: Grain.tile)
            .resizable(resizingMode: .tile)
            .blendMode(blend)
            .opacity(amount)
            .clipShape(shape)
            .allowsHitTesting(false)
    }
}

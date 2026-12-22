import SwiftUI

/// The small companion beside the hardware notch. Uses the same silhouette as the
/// larger bird, rather than a separate pair of cartoon eyes.
struct BirdEyes: View {
    var scale: CGFloat = 1
    var sleeping = false
    var look: CGSize = .zero
    var eyeColor: Color = Theme.textInverse
    var beak: CGFloat = 0

    var body: some View {
        NidoBird(width: 34 * scale, sleeping: sleeping, look: look,
                 beakOpen: beak, color: eyeColor)
            .frame(width: 40 * scale, height: 28 * scale)
    }
}

/// Shared by reminders, the drop target and the optional voice character.
struct BirdIcon: View {
    var size: CGFloat = 44
    var look: CGSize = CGSize(width: 0.45, height: -0.35)
    var excited = false
    var beakOpen: CGFloat = 0
    @State private var hovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NidoBird(width: size * 0.95, look: look, excited: excited,
                 beakOpen: beakOpen)
            .rotationEffect(.degrees(!reduceMotion && (hovering || excited) ? -3 : 0))
            .frame(width: size, height: size)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.24), value: hovering)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.24), value: excited)
            .onHover { hovering = $0 }
            .accessibilityHidden(true)
    }
}

/// A matte pearl bird: one continuous curve, a small folded crest and ink features.
/// The upward terminal recalls the compact N without changing the approved logo.
private struct NidoBird: View {
    var width: CGFloat
    var sleeping = false
    var look: CGSize = .zero
    var excited = false
    var beakOpen: CGFloat = 0
    var color: Color = Theme.textInverse
    @State private var blink = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var u: CGFloat { width / 48 }
    private var gaze: CGSize {
        CGSize(width: max(-1, min(1, look.width)) * 1.15 * u,
               height: max(-1, min(1, look.height)) * 0.85 * u)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            NidoBirdShape().fill(color)
            GrainOverlay(shape: NidoBirdShape(), amount: 0.12)
            eye.position(x: 16.5 * u, y: 20 * u).offset(gaze)
            eye.position(x: 29.5 * u, y: 20 * u).offset(gaze)
            NidoBirdBeak(open: beakOpen)
                .fill(Theme.ink.opacity(0.9))
                .frame(width: 7 * u, height: 7 * u)
                .position(x: 23 * u, y: 26.5 * u)
                .offset(x: gaze.width * 0.45, y: gaze.height * 0.45)
        }
        .frame(width: width, height: 40 * u)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: look)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: sleeping)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: beakOpen)
        .task(id: sleeping || reduceMotion) {
            blink = false
            guard !sleeping, !reduceMotion, !DesignPreview.isActive else { return }
            while !Task.isCancelled {
                do {
                    try await Task.sleep(nanoseconds: UInt64.random(in: 3_800_000_000...7_000_000_000))
                    withAnimation(.easeIn(duration: 0.08)) { blink = true }
                    try await Task.sleep(nanoseconds: 120_000_000)
                    withAnimation(.easeOut(duration: 0.12)) { blink = false }
                } catch { return }
            }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder private var eye: some View {
        if sleeping {
            NidoBirdLid()
                .stroke(Theme.ink, style: StrokeStyle(lineWidth: 1.35 * u, lineCap: .round))
                .frame(width: 5.5 * u, height: 3 * u)
        } else {
            Capsule().fill(Theme.ink)
                .frame(width: 3.8 * u, height: (excited ? 6.4 : 5.6) * u)
                .scaleEffect(x: 1, y: blink && !excited ? 0.2 : 1)
        }
    }
}

private struct NidoBirdShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        // Matching handles at every join keep the silhouette smooth at icon scale.
        // The short crest segment rounds the tip without losing its upward gesture.
        p.move(to: CGPoint(x: 6, y: 22))
        p.addCurve(to: CGPoint(x: 17, y: 7.2), control1: CGPoint(x: 6, y: 12.5), control2: CGPoint(x: 11, y: 7.2))
        p.addCurve(to: CGPoint(x: 27, y: 11), control1: CGPoint(x: 23, y: 7.2), control2: CGPoint(x: 23.5, y: 11))
        p.addCurve(to: CGPoint(x: 35.55, y: 4.7), control1: CGPoint(x: 30.5, y: 11), control2: CGPoint(x: 35.15, y: 6.4))
        p.addCurve(to: CGPoint(x: 37.15, y: 4.35), control1: CGPoint(x: 35.95, y: 3), control2: CGPoint(x: 36.5, y: 3.5))
        p.addCurve(to: CGPoint(x: 42, y: 22), control1: CGPoint(x: 37.8, y: 5.2), control2: CGPoint(x: 42, y: 14))
        p.addCurve(to: CGPoint(x: 25, y: 38), control1: CGPoint(x: 42, y: 30), control2: CGPoint(x: 35.5, y: 38))
        p.addCurve(to: CGPoint(x: 6, y: 22), control1: CGPoint(x: 14.5, y: 38), control2: CGPoint(x: 6, y: 31.5))
        p.closeSubpath()
        return p.applying(CGAffineTransform(scaleX: r.width / 48, y: r.height / 40))
            .applying(CGAffineTransform(translationX: r.minX, y: r.minY))
    }
}

private struct NidoBirdLid: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.midX, y: r.maxY))
        return p
    }
}

/// A rounded beak that opens smoothly when a file approaches the notch.
private struct NidoBirdBeak: Shape {
    var open: CGFloat
    var animatableData: CGFloat {
        get { open }
        set { open = newValue }
    }

    func path(in r: CGRect) -> Path {
        let amount = max(0, min(1, open))
        let top = r.minY + r.height * (0.25 - 0.25 * amount)
        let bottom = r.minY + r.height * (0.7 + 0.25 * amount)
        let depth = bottom - top
        let side = top + depth * max(0.12, 0.42 * amount)
        let left = r.minX + r.width * 0.08
        let right = r.maxX - r.width * 0.08
        let width = right - left
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: top))
        p.addCurve(to: CGPoint(x: right, y: side),
                   control1: CGPoint(x: r.midX + width * 0.28, y: top),
                   control2: CGPoint(x: right, y: top))
        p.addCurve(to: CGPoint(x: r.midX, y: bottom),
                   control1: CGPoint(x: right, y: side + depth * 0.5),
                   control2: CGPoint(x: r.midX + width * 0.24, y: bottom))
        p.addCurve(to: CGPoint(x: left, y: side),
                   control1: CGPoint(x: r.midX - width * 0.24, y: bottom),
                   control2: CGPoint(x: left, y: side + depth * 0.5))
        p.addCurve(to: CGPoint(x: r.midX, y: top),
                   control1: CGPoint(x: left, y: top),
                   control2: CGPoint(x: r.midX - width * 0.28, y: top))
        p.closeSubpath()
        return p
    }
}

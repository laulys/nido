import SwiftUI

// Orbs drawn in Nido's own language: the black glossy bird of the icon, the pastel cards
// (lavender, sand, mint) and their grain. Each one is quiet at rest and answers the voice level.

/// «Pájaro»: the orb is the bird of the icon. It blinks at rest; while you talk it looks up,
/// its tufts lift and a sand ring breathes with your voice.
struct BirdOrb: View {
    var level: CGFloat
    var listening: Bool
    var size: CGFloat = 150
    @State private var blink = false

    var body: some View {
        let s = size
        ZStack {
            Circle().fill(Theme.lavender.opacity(listening ? 0.22 : 0.08)).blur(radius: 22)
                .scaleEffect(1 + level * 0.25)
            Circle()
                .fill(LinearGradient(colors: [Color(hex: 0x24202F), Color(hex: 0x060509)], startPoint: .top, endPoint: .center))
            Circle()
                .fill(RadialGradient(colors: [Theme.lavender.opacity(0.4), Theme.sand.opacity(0.2), .clear],
                                     center: UnitPoint(x: 0.55, y: 1.05), startRadius: 0, endRadius: s * 0.6))
            Circle().strokeBorder(LinearGradient(colors: [Theme.lavender.opacity(0.7), Theme.sand.opacity(0.55)],
                                                 startPoint: .top, endPoint: .bottom), lineWidth: 1.5)
            if listening {
                Circle().strokeBorder(Theme.sand.opacity(0.75), lineWidth: 2)
                    .scaleEffect(1.06 + level * 0.12)
            }
            HStack(spacing: s * 0.012) {
                tuft.rotationEffect(.degrees(listening ? -26 : -14), anchor: .bottom)
                tuft.scaleEffect(0.82, anchor: .bottom).rotationEffect(.degrees(listening ? 30 : 18), anchor: .bottom)
            }
            .position(x: s * 0.51, y: s * 0.2)
            eye.position(x: s * 0.36, y: s * 0.47)
            eye.position(x: s * 0.64, y: s * 0.47)
            Triangle().fill(Theme.beak)
                .frame(width: s * 0.14, height: s * 0.1)
                .position(x: s * 0.5, y: s * 0.66)
        }
        .frame(width: s, height: s)
        .scaleEffect(listening ? 1 + level * 0.06 : 1)
        .animation(.easeOut(duration: 0.12), value: level)
        .animation(.spring(response: 0.35, dampingFraction: 0.6), value: listening)
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64.random(in: 2_500_000_000...5_500_000_000))
                withAnimation(.easeIn(duration: 0.07)) { blink = true }
                try? await Task.sleep(nanoseconds: 110_000_000)
                withAnimation(.easeOut(duration: 0.12)) { blink = false }
            }
        }
    }

    private var tuft: some View {
        Ellipse()
            .fill(LinearGradient(colors: [Theme.lavender, Theme.lavender, Theme.sand], startPoint: .top, endPoint: .bottom))
            .frame(width: size * 0.1, height: size * 0.14)
    }

    private var eye: some View {
        let d = size * 0.25
        let up: CGFloat = listening ? -0.35 : 0
        return ZStack {
            Circle().fill(Color.white)
            Circle().fill(Theme.ink).frame(width: d * 0.46, height: d * 0.46)
                .offset(x: d * 0.08, y: d * (up * 0.4))
            Circle().fill(Color.white).frame(width: d * 0.13, height: d * 0.13)
                .offset(x: d * 0.16, y: d * (up * 0.4 - 0.08))
        }
        .frame(width: d, height: d)
        .scaleEffect(x: 1, y: blink && !listening ? 0.08 : 1)
    }
}

/// «Perla»: a soft pastel pearl with the cards' grain and a gentle highlight; its colours drift slowly
/// and it swells with your voice.
struct PearlOrb: View {
    var level: CGFloat
    var listening: Bool
    var size: CGFloat = 150

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !listening)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            let a = Angle(radians: listening ? t * 0.6 : 0.6)
            ZStack {
                Circle().fill(Theme.sand.opacity(listening ? 0.25 : 0.1)).blur(radius: 24)
                    .scaleEffect(1.05 + level * 0.3)
                // Three colour pools that drift round, so the pearl never turns grey.
                ZStack {
                    Circle().fill(Theme.lavender)
                    Circle().fill(Theme.sand).frame(width: size * 0.7).offset(x: cos(a.radians) * size * 0.22, y: sin(a.radians) * size * 0.22)
                    Circle().fill(Theme.mint).frame(width: size * 0.6).offset(x: cos(a.radians + 2.3) * size * 0.25, y: sin(a.radians + 2.3) * size * 0.25)
                }
                .blur(radius: size * 0.12)
                .clipShape(Circle())
                Circle().fill(RadialGradient(colors: [Color.white.opacity(0.6), .clear],
                                             center: UnitPoint(x: 0.35, y: 0.28), startRadius: 2, endRadius: size * 0.42))
                Circle().fill(LinearGradient(colors: [.clear, Theme.ink.opacity(0.16)], startPoint: .center, endPoint: .bottom))
                GrainOverlay(shape: Circle(), amount: 0.22)
                Circle().strokeBorder(Color.white.opacity(0.4), lineWidth: 1)
            }
            .frame(width: size, height: size)
            .scaleEffect(listening ? 1 + level * 0.1 : 1)
        }
        .animation(.easeOut(duration: 0.12), value: level)
    }
}

/// «Ondas»: three rings in the cards' colours, breathing slowly at rest and opening with your voice.
struct RingsOrb: View {
    var level: CGFloat
    var listening: Bool
    var size: CGFloat = 150

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            let breathe = CGFloat(sin(t * (listening ? 3 : 1.2)) * 0.5 + 0.5)
            ZStack {
                ring(Theme.mint, 1.0, breathe, 0)
                ring(Theme.sand, 0.76, breathe, 0.33)
                ring(Theme.lavender, 0.52, breathe, 0.66)
                Circle().fill(Theme.lavender.opacity(0.9)).frame(width: size * 0.2, height: size * 0.2)
                    .scaleEffect(1 + level * 0.5)
            }
            .frame(width: size, height: size)
        }
        .animation(.easeOut(duration: 0.12), value: level)
    }

    private func ring(_ color: Color, _ scale: CGFloat, _ breathe: CGFloat, _ phase: CGFloat) -> some View {
        let grow = (listening ? 0.06 + level * 0.14 : 0.04) * (breathe + phase * 0.2)
        return Circle()
            .strokeBorder(color.opacity(0.85), lineWidth: size * 0.045)
            .frame(width: size * scale, height: size * scale)
            .scaleEffect(1 + grow)
            .opacity(0.55 + 0.45 * Double(1 - phase * 0.4))
    }
}

/// «Pétalos»: six soft petals in lavender, sand and mint, like a small flower; they turn slowly
/// and open wider while you talk.
struct PetalsOrb: View {
    var level: CGFloat
    var listening: Bool
    var size: CGFloat = 150

    private let colors: [Color] = [Theme.lavender, Theme.sand, Theme.mint, Theme.lavender, Theme.sand, Theme.mint]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !listening)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            let spin = listening ? t * 20 : 15
            let open = listening ? 0.2 + level * 0.18 : 0.14
            ZStack {
                Circle().fill(Theme.lavender.opacity(listening ? 0.2 : 0.07)).blur(radius: 22)
                ForEach(0..<6, id: \.self) { i in
                    Ellipse()
                        .fill(colors[i].opacity(0.92))
                        .frame(width: size * 0.3, height: size * 0.46)
                        .offset(y: -size * open)
                        .rotationEffect(.degrees(Double(i) * 60 + spin))
                        .blendMode(.normal)
                }
                Circle().fill(Theme.ink).frame(width: size * 0.18, height: size * 0.18)
                Circle().fill(Theme.beak).frame(width: size * 0.07, height: size * 0.07)
            }
            .frame(width: size, height: size)
        }
        .animation(.easeOut(duration: 0.12), value: level)
    }
}

struct Triangle: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

/// «Aura»: a ring of white dots and white sound bars in the middle, on a deep ground.
/// At rest the dots barely breathe; while you talk everything moves: the bars jump with your voice,
/// a wave of swelling dots runs round the ring, the ring turns and grows with how loud you speak.
struct AuraOrb: View {
    var level: CGFloat
    var listening: Bool
    var size: CGFloat = 166

    private let dots = 46
    private let bars = 15

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 40)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            // The raw level is small for normal speech: lift it so a normal voice already moves a lot.
            let v = listening ? min(1, 0.25 + Double(level) * 1.8) : 0
            let spin = listening ? t * 0.9 : 0
            ZStack {
                Circle().fill(Theme.lavender.opacity(listening ? 0.18 + 0.2 * v : 0.08))
                    .frame(width: size * 0.7, height: size * 0.7).blur(radius: size * 0.12)
                // The ring of dots.
                ForEach(0..<dots, id: \.self) { i in
                    let a = Double(i) / Double(dots) * 2 * .pi - .pi / 2 + spin
                    let w1 = 0.5 + 0.5 * sin(t * (listening ? 7 : 1.1) - Double(i) * 0.5)
                    let w2 = 0.5 + 0.5 * sin(t * 4.3 + Double(i) * 0.9)
                    let wave = listening ? w1 * 0.7 + w2 * 0.3 : w1
                    let d = size * (0.016 + (listening ? 0.026 * v * wave + 0.006 : 0.007 * wave))
                    let r = size * (0.44 + (listening ? 0.035 * v * w2 : 0))
                    Circle().fill(Color.white.opacity(0.45 + 0.55 * wave))
                        .frame(width: d * 2, height: d * 2)
                        .offset(x: cos(a) * r, y: sin(a) * r)
                }
                // The sound bars: tallest in the middle, jumping with the voice.
                HStack(spacing: size * 0.016) {
                    ForEach(0..<bars, id: \.self) { i in
                        let centre = 1 - abs(Double(i - bars / 2)) / Double(bars / 2 + 1)
                        let move = abs(sin(t * 11 + Double(i) * 1.7) * cos(t * 4.7 + Double(i) * 0.8))
                        let h = listening
                            ? size * (0.05 + (0.15 + 0.85 * centre) * 0.42 * v * (0.25 + 0.75 * move))
                            : size * (0.05 + centre * 0.08)
                        Capsule().fill(Color.white)
                            .frame(width: size * 0.02, height: h)
                    }
                }
            }
            .frame(width: size, height: size)
            .scaleEffect(listening ? 1 + 0.06 * v : 1)
        }
        .animation(.easeOut(duration: 0.08), value: level)
    }
}

/// The ground of the Voz card with Aura: deep ink with a quiet lavender light and a touch of teal,
/// more serious than the pastels.
struct AuraGround: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x2B2838), Color(hex: 0x17161E)],
                           startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [Color(hex: 0x6C5C8E).opacity(0.75), .clear], center: UnitPoint(x: 0.25, y: 0.15),
                           startRadius: 0, endRadius: 230)
            RadialGradient(colors: [Color(hex: 0x3E6A66).opacity(0.6), .clear], center: UnitPoint(x: 0.95, y: 0.95),
                           startRadius: 0, endRadius: 200)
            RadialGradient(colors: [Color(hex: 0x8A6E5A).opacity(0.35), .clear], center: UnitPoint(x: 0.9, y: 0.1),
                           startRadius: 0, endRadius: 160)
        }
    }
}

import SwiftUI

/// The Nido bird: two eyes and a small beak. Eyes open while the Mac is kept awake,
/// closed when it may sleep. It blinks now and then and looks toward the pointer.
struct BirdEyes: View {
    var scale: CGFloat = 1
    var sleeping = false
    var look: CGSize = .zero
    var eyeColor: Color = .white
    /// 0 closed … 1 wide open, as something is dragged toward the notch: it gapes like a chick
    /// in the nest asking for food.
    var beak: CGFloat = 0

    @State private var blink = false

    var body: some View {
        let s = scale
        ZStack(alignment: .topLeading) {
            eye.scaleEffect(1 + 0.12 * beak).offset(x: 4 * s, y: 2 * s)
            eye.scaleEffect(1 + 0.12 * beak).offset(x: 24 * s, y: 2 * s)
            ChickBeak(open: beak)
                .frame(width: 15 * s, height: 16 * s)
                .offset(x: 12.5 * s, y: 12.5 * s)
        }
        .frame(width: 40 * s, height: 24 * s, alignment: .topLeading)
        .animation(.easeInOut(duration: 0.25), value: sleeping)
        .animation(.spring(response: 0.4, dampingFraction: 0.72), value: beak)
        .task(id: sleeping) {
            guard !sleeping else { return }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64.random(in: 3_000_000_000...6_500_000_000))
                withAnimation(.easeIn(duration: 0.08)) { blink = true }
                try? await Task.sleep(nanoseconds: 120_000_000)
                withAnimation(.easeOut(duration: 0.12)) { blink = false }
            }
        }
    }

    @ViewBuilder private var eye: some View {
        let s = scale
        if sleeping {
            ClosedLid()
                .stroke(eyeColor, style: StrokeStyle(lineWidth: 1.8 * s, lineCap: .round))
                .frame(width: 12 * s, height: 6 * s)
                .offset(y: 4 * s)
        } else {
            ZStack {
                Circle().fill(eyeColor)
                Circle().fill(Theme.ink)
                    .frame(width: 6 * s, height: 6 * s)
                    .offset(x: look.width * 2.2 * s, y: look.height * 2.2 * s)
                Circle().fill(Color.white)
                    .frame(width: 2 * s, height: 2 * s)
                    .offset(x: look.width * 2.2 * s + 1.2 * s, y: look.height * 2.2 * s - 1.2 * s)
            }
            .frame(width: 12 * s, height: 12 * s)
            .scaleEffect(x: 1, y: blink ? 0.1 : 1)
        }
    }
}

private struct ClosedLid: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX + 1, y: r.minY + 1))
        p.addQuadCurve(to: CGPoint(x: r.maxX - 1, y: r.minY + 1), control: CGPoint(x: r.midX, y: r.maxY + 2))
        return p
    }
}

/// The app icon, alive: the black glossy bird of Nido's icon. Its eyes follow the pointer,
/// it blinks now and then, and the two feather tufts sway a little when the pointer is on it.
struct BirdIcon: View {
    var size: CGFloat = 44
    /// Where to look, -1…1 on each axis; by default up and to the side, as in the app icon.
    var look: CGSize = CGSize(width: 0.45, height: -0.35)
    /// Something is being brought to it: eyes wide, tufts up, a little hop.
    var excited = false
    /// 0 closed … 1 wide open, as something is dragged toward it.
    var beakOpen: CGFloat = 0

    @State private var blink = false
    @State private var hovering = false
    /// The beak as drawn: starts closed and springs to `beakOpen`, so it never pops open.
    @State private var beakNow: CGFloat = 0

    var body: some View {
        let s = size
        let shape = RoundedRectangle(cornerRadius: s * 0.27, style: .continuous)
        ZStack {
            // Ground: deep black with a soft lavender-to-sand glow at the bottom.
            shape.fill(LinearGradient(colors: [Color(hex: 0x1B1826), Color(hex: 0x050408)],
                                      startPoint: .top, endPoint: .center))
            shape.fill(RadialGradient(colors: [Theme.lavender.opacity(0.35), Theme.sand.opacity(0.18), .clear],
                                      center: UnitPoint(x: 0.55, y: 1.05), startRadius: 0, endRadius: s * 0.6))
            shape.strokeBorder(LinearGradient(colors: [Theme.lavender.opacity(0.6), Theme.sand.opacity(0.5)],
                                              startPoint: .top, endPoint: .bottom), lineWidth: max(1, s * 0.022))

            // Two feather tufts.
            HStack(spacing: s * 0.01) {
                tuft.rotationEffect(.degrees(hovering || excited ? -26 : -14), anchor: .bottom)
                    .scaleEffect(excited ? 1.15 : 1, anchor: .bottom)
                tuft.scaleEffect(excited ? 0.95 : 0.82, anchor: .bottom).rotationEffect(.degrees(hovering || excited ? 30 : 18), anchor: .bottom)
            }
            .frame(height: s * 0.16)
            .position(x: s * 0.51, y: s * 0.16)

            // Eyes.
            eye.position(x: s * 0.34, y: s * 0.46)
            eye.position(x: s * 0.66, y: s * 0.46)

            // Beak: the icon's, and as something comes it gapes like a chick asking for food.
            ChickBeak(open: beakNow)
                .frame(width: s * 0.24, height: s * 0.256)
                .position(x: s * 0.5, y: s * (0.62 - 0.024 + 0.128))
        }
        .frame(width: s, height: s)
        .clipShape(shape)
        .animation(.spring(response: 0.35, dampingFraction: 0.55), value: hovering)
        .animation(.spring(response: 0.3, dampingFraction: 0.5), value: excited)
        .animation(.easeOut(duration: 0.18), value: look)
        .onAppear {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.7).delay(0.12)) { beakNow = beakOpen }
        }
        .onChange(of: beakOpen) { _, v in
            withAnimation(.spring(response: 0.4, dampingFraction: 0.68)) { beakNow = v }
        }
        .onHover { hovering = $0 }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64.random(in: 2_800_000_000...6_000_000_000))
                withAnimation(.easeIn(duration: 0.07)) { blink = true }
                try? await Task.sleep(nanoseconds: 110_000_000)
                withAnimation(.easeOut(duration: 0.12)) { blink = false }
            }
        }
        .accessibilityHidden(true)
    }

    private var tuft: some View {
        Ellipse()
            .fill(LinearGradient(colors: [Theme.lavender, Theme.lavender, Theme.sand], startPoint: .top, endPoint: .bottom))
            .frame(width: size * 0.12, height: size * 0.17)
    }

    private var eye: some View {
        let d = size * 0.29
        let travel = d * 0.2
        return ZStack {
            Circle().fill(Color.white)
            Circle().fill(Theme.ink)
                .frame(width: d * 0.46, height: d * 0.46)
                .offset(x: look.width * travel, y: look.height * travel)
            Circle().fill(Color.white)
                .frame(width: d * 0.13, height: d * 0.13)
                .offset(x: look.width * travel + d * 0.08, y: look.height * travel - d * 0.08)
        }
        .frame(width: d, height: d)
        .scaleEffect(excited ? 1.14 : 1)
        .scaleEffect(x: 1, y: blink && !excited ? 0.08 : 1)
    }
}

/// The icon's beak: a triangle with soft corners.
private struct IconBeak: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let c = r.width * 0.12
        p.move(to: CGPoint(x: r.minX + c, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - c, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX - c * 0.6, y: r.minY + c * 1.1), control: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.midX + c * 0.5, y: r.maxY - c * 0.4))
        p.addQuadCurve(to: CGPoint(x: r.midX - c * 0.5, y: r.maxY - c * 0.4), control: CGPoint(x: r.midX, y: r.maxY + c * 0.3))
        p.addLine(to: CGPoint(x: r.minX + c * 0.6, y: r.minY + c * 1.1))
        p.addQuadCurve(to: CGPoint(x: r.minX + c, y: r.minY), control: CGPoint(x: r.minX, y: r.minY))
        p.closeSubpath()
        return p
    }
}


/// The beak, from closed to a chick's open gape in one shape: the flat top of the closed
/// triangle rises to a point, its corners slide down to the sides, it grows, and the yellow
/// inside opens from nothing. Animatable, so every step in between is drawn: no jump.
/// Drawn on a 15 × 16 grid; closed, the triangle spans x 2.5…12.5, y 1.5…8.5.
struct ChickBeak: View {
    var open: CGFloat

    var body: some View {
        ZStack {
            BeakShape(open: open, inner: false).fill(Theme.beak)
            BeakShape(open: open, inner: true).fill(Color(hex: 0xF3C25A))
        }
    }
}

private struct BeakShape: Shape {
    var open: CGFloat
    var inner: Bool

    var animatableData: CGFloat {
        get { open }
        set { open = newValue }
    }

    func path(in r: CGRect) -> Path {
        let u = r.width / 15
        let o = max(0, min(1, open))
        var w = (10 + 5 * o) * u, h = (7 + 8 * o) * u
        let cx = r.minX + 7.5 * u
        var top = r.minY + (1.5 - 1.5 * o) * u
        var side = top + h / 2 * o
        if inner {
            // The yellow inside: a small diamond in the middle that grows with the opening.
            let mid = top + h / 2
            w *= 0.62 * o; h *= 0.54 * o
            top = mid - h / 2; side = mid
            if o < 0.02 { return Path() }
        }
        let left = CGPoint(x: cx - w / 2, y: side)
        let right = CGPoint(x: cx + w / 2, y: side)
        let peak = CGPoint(x: cx, y: top)
        let tip = CGPoint(x: cx, y: top + h)
        var p = Path()
        p.move(to: peak)
        p.addQuadCurve(to: right, control: CGPoint(x: right.x - w * 0.18, y: top + (side - top) * 0.25))
        p.addQuadCurve(to: tip, control: CGPoint(x: cx + w * 0.16, y: tip.y - h * 0.18))
        p.addQuadCurve(to: left, control: CGPoint(x: cx - w * 0.16, y: tip.y - h * 0.18))
        p.addQuadCurve(to: peak, control: CGPoint(x: left.x + w * 0.18, y: top + (side - top) * 0.25))
        p.closeSubpath()
        return p
    }
}

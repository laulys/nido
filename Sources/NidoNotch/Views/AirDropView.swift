import SwiftUI

/// AirDrop in the notch. Receiving: phone icon, «Recibiendo · 1 elemento», a progress ring.
/// Received: the same block in Nido's colours with a few twinkling dots and a check; click to open.
struct AirDropView: View {
    @ObservedObject var vm: NotchViewModel
    @ObservedObject var airdrop: AirDropWatcher

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: vm.notchSize.height)
            Group {
                switch airdrop.state {
                case .receiving(let fraction, let count):
                    row(caption: "Recibiendo", count: count) { ProgressRing(fraction: fraction) }
                case .received(let urls):
                    Button { airdrop.openReceived() } label: {
                        row(caption: "Por AirDrop", count: urls.count) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Theme.mint)
                                .frame(width: 30, height: 30)
                                .overlay(Circle().strokeBorder(Theme.mint, lineWidth: 2))
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.nido)
                    .help(urls.count == 1 ? "Abrir \(urls[0].lastPathComponent)" : "Ver en Finder")
                    .accessibilityLabel("Recibido por AirDrop, \(urls.count) \(urls.count == 1 ? "elemento" : "elementos"). Abrir")
                case .idle:
                    Color.clear
                }
            }
            .padding(.horizontal, 26)
            .frame(maxHeight: .infinity)
        }
    }

    private func row<Trailing: View>(caption: String, count: Int, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "iphone")
                .font(.system(size: 24, weight: .regular))
                .foregroundStyle(.white.opacity(0.85))
            VStack(alignment: .leading, spacing: 1) {
                Text(caption).font(.system(size: 12, weight: .medium)).foregroundStyle(.white.opacity(0.6))
                Text(count == 1 ? "1 elemento" : "\(count) elementos")
                    .font(Theme.text(16, .semibold)).foregroundStyle(.white)
            }
            Spacer(minLength: 0)
            trailing()
        }
    }
}

/// A thin white ring that fills as the file arrives, with the percentage inside.
struct ProgressRing: View {
    var fraction: Double
    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.18), lineWidth: 2.5)
            Circle().trim(from: 0, to: max(0.02, fraction))
                .stroke(Color.white, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.25), value: fraction)
            Text("\(Int((fraction * 100).rounded()))")
                .font(.system(size: 10, weight: .semibold)).monospacedDigit()
                .foregroundStyle(.white)
        }
        .frame(width: 30, height: 30)
        .accessibilityLabel("Recibido \(Int(fraction * 100)) por ciento")
    }
}

/// The «recibido» background: Nido's lavender, mint and sand, deep enough for white text,
/// with small dots that twinkle.
struct AirDropGlow: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.lavender, Color(hex: 0x6F8FA8), Theme.mint],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [Theme.sand.opacity(0.55), .clear], center: UnitPoint(x: 0.7, y: 0.9),
                           startRadius: 4, endRadius: 160)
            Color.black.opacity(0.42)
            TimelineView(.animation(minimumInterval: 1 / 20)) { ctx in
                let t = ctx.date.timeIntervalSinceReferenceDate
                Canvas { g, size in
                    for i in 0..<22 {
                        let fx = (sin(Double(i) * 12.9898) * 43758.5453).truncatingRemainder(dividingBy: 1)
                        let fy = (sin(Double(i) * 78.233) * 12345.678).truncatingRemainder(dividingBy: 1)
                        let x = abs(fx) * size.width, y = abs(fy) * size.height
                        let a = 0.25 + 0.75 * (0.5 + 0.5 * sin(t * 2.2 + Double(i) * 1.7))
                        let r = i % 5 == 0 ? 1.6 : 1.0
                        g.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                               with: .color(.white.opacity(a * 0.8)))
                    }
                }
            }
        }
    }
}

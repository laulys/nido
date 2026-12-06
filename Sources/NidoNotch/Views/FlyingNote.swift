import SwiftUI

/// After a voice note: a small paper note pops out of the orb, shows what Nido understood
/// («Reunión · mié 9 dic · 10:00») and flies into its place — Calendario, Hoy or Clips.
struct FlyingNote: View {
    let result: NidoStore.VoiceResult
    let from: CGPoint
    let to: CGPoint
    let done: () -> Void
    /// Snapshots start already shown; the app starts hidden in the orb.
    var still = false

    @State private var phase = 0 // 0 hidden in the orb, 1 shown above it, 2 flown into place

    private var symbol: String {
        switch result.kind {
        case .event: return "calendar"
        case .task: return "checklist"
        case .note: return "note.text"
        }
    }

    private var destination: String {
        switch result.kind {
        case .event: return "AL CALENDARIO"
        case .task: return "A HOY"
        case .note: return "A CLIPS"
        }
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: 12, weight: .semibold))
                Text(destination).font(Theme.dots(11))
            }
            .opacity(0.6)
            Text(result.title).font(Theme.text(16, .semibold)).lineLimit(2)
            if let when = result.when {
                Text(when).font(Theme.dots(13))
                    .padding(.horizontal, 8).frame(height: 22)
                    .background(Capsule().fill(Color.white.opacity(0.55)))
            }
        }
        .foregroundStyle(Theme.text)
        .padding(14)
        .frame(width: 190, alignment: .leading)
        .background(shape.fill(Theme.cardNote))
        .overlay(GrainOverlay(shape: shape))
        .shadow(color: Color.black.opacity(0.18), radius: 16, y: 8)
        .scaleEffect((still ? 1 : phase) == 0 ? 0.25 : ((still ? 1 : phase) == 1 ? 1 : 0.3))
        .opacity((still ? 1 : phase) == 0 ? 0 : ((still ? 1 : phase) == 1 ? 1 : 0))
        .position((still ? 1 : phase) == 2 ? to : CGPoint(x: from.x, y: from.y - ((still ? 1 : phase) == 1 ? 40 : 0)))
        .allowsHitTesting(false)
        .onAppear {
            if still { phase = 1; return }
            withAnimation(.spring(response: 0.38, dampingFraction: 0.72)) { phase = 1 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
                withAnimation(.easeIn(duration: 0.55)) { phase = 2 }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.95) { done() }
        }
    }
}

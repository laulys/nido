import SwiftUI
import ThinkingOrbsKit

/// Which orb the Voz card shows. «Nido» is our soft sphere; the rest are the nine dotted
/// Thinking Orbs (Jakub Antalik, MIT), tinted with Nido's colours or left white.
enum OrbStyle: String, CaseIterable, Identifiable {
    case aura, bird, pearl, rings, petals
    case nido, breathing, listening, weaving, composing, searching, connecting, solving, working, shaping

    var id: String { rawValue }

    var name: String {
        switch self {
        case .aura: return "Aura"
        case .bird: return "Pájaro"
        case .pearl: return "Perla"
        case .rings: return "Ondas"
        case .petals: return "Pétalos"
        case .nido: return "Nido"
        case .breathing: return "Respira"
        case .listening: return "Escucha"
        case .weaving: return "Teje"
        case .composing: return "Compone"
        case .searching: return "Busca"
        case .connecting: return "Conecta"
        case .solving: return "Resuelve"
        case .working: return "Trabaja"
        case .shaping: return "Da forma"
        }
    }

    var dotted: OrbState? { OrbState(rawValue: rawValue) }
}

enum OrbTint: String, CaseIterable, Identifiable {
    case nido, white, mint, lavender
    var id: String { rawValue }
    var name: String {
        switch self {
        case .nido: return "Degradado Nido"
        case .white: return "Blanco"
        case .mint: return "Menta"
        case .lavender: return "Lavanda"
        }
    }
    var fill: AnyShapeStyle {
        switch self {
        case .nido: return AnyShapeStyle(LinearGradient(colors: [Theme.lavender, Theme.sand, Theme.mint],
                                                        startPoint: .topLeading, endPoint: .bottomTrailing))
        case .white: return AnyShapeStyle(Color.white)
        case .mint: return AnyShapeStyle(Theme.mint)
        case .lavender: return AnyShapeStyle(Theme.lavender)
        }
    }
}

/// Voz: a large orb. Tap it and speak; Nido writes it down, turns it into a note and files it.
/// If it sounds like a task («llamar al cliente a las 5»), it also goes to Hoy.
struct VoiceCard: View {
    @ObservedObject var voice: VoiceNotes
    @AppStorage("nido.orb.style") private var styleRaw = OrbStyle.composing.rawValue
    @AppStorage("nido.orb.tint") private var tintRaw = OrbTint.nido.rawValue

    private var style: OrbStyle { OrbStyle(rawValue: styleRaw) ?? .nido }
    private var tint: OrbTint { OrbTint(rawValue: tintRaw) ?? .nido }

    @FocusState private var orbFocused: Bool
    @State private var hovering = false

    private var listening: Bool { voice.state == .listening }

    var body: some View {
        if style == .aura {
            // Aura sits on its own pastel ground, with the same grain, corner and handle as every card.
            let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
            ZStack(alignment: .top) {
                AuraGround().clipShape(shape)
                GrainOverlay(shape: shape)
                Capsule().fill(Color.white.opacity(0.3)).frame(width: 32, height: 4).padding(.top, 8)
                content
            }
        } else {
            CardBackground(color: Color(hex: 0x2A2733)) { content }
        }
    }


    private var content: some View {
        Group {
            // Only the orb, clean, with one quiet line under it: the whole orb is the button.
            // The small control at the top right still chooses the orb.
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    orbMenu
                }
                Spacer(minLength: 0)
                orbButton
                Spacer(minLength: 0)
                // While recording, what it hears (nothing else ever shows here).
                Group {
                    if listening, style == .aura {
                        // Aura shows what it hears as you speak: the last words, white, two lines.
                        Text(voice.transcript.isEmpty ? "Te escucho…" : voice.transcript)
                            .font(Theme.text(14, .medium))
                            .foregroundStyle(.white.opacity(voice.transcript.isEmpty ? 0.6 : 0.95))
                            .lineLimit(2)
                            .truncationMode(.head)
                            .animation(.easeOut(duration: 0.15), value: voice.transcript)
                    } else if listening, !voice.transcript.isEmpty {
                        Text(voice.transcript).lineLimit(2)
                    } else if let m = voice.lastMessage, m.hasPrefix("No te he oído") {
                        Text(m)
                    } else if voice.state == .denied {
                        Text("Activa el micrófono y el reconocimiento de voz en Ajustes del Sistema › Privacidad y seguridad.")
                    } else if listening {
                        Text("Te escucho… ↩ para guardar")
                    } else {
                        Text("Dímelo y yo lo ordeno.")
                    }
                }
                .font(Theme.text(13, .regular))
                .foregroundStyle(.white.opacity(style == .aura ? 0.65 : 0.55))
                .multilineTextAlignment(.center)
                .frame(height: 40)
            }
            .padding(CardMetrics.inset)
        }
    }

    /// The orb as one big round button: mouse, keyboard (Tab, then ↩ or space) and VoiceOver.
    private var orbButton: some View {
        Button { voice.toggle() } label: {
            ZStack {
                OrbView(style: style, tint: tint, level: voice.level,
                        listening: listening, saving: voice.state == .saving)
                    .frame(width: 150, height: 150)
                                // Hover: a faint ring. Recording: a sand ring. Keyboard focus: a clear white one.
                Circle()
                    .strokeBorder(orbFocused ? Color.white.opacity(0.9)
                                  : listening && style != .aura ? Theme.sand.opacity(0.75)
                                  : Color.white.opacity(hovering ? 0.22 : 0),
                                  lineWidth: orbFocused || listening ? 2 : 1)
                    .frame(width: 162, height: 162)
            }
            .frame(width: 166, height: 166)
            .contentShape(Circle())
        }
        .buttonStyle(OrbPressStyle(hovering: hovering))
        .onHover { hovering = $0 }
        .focusable(interactions: .activate)
        .focused($orbFocused)
        .focusEffectDisabled()
        .onKeyPress(keys: [.return, .space], phases: .down) { _ in
            // While recording, ↩ is already caught by the notch (it stops and saves).
            guard !listening else { return .ignored }
            voice.toggle()
            return .handled
        }
        .help(listening ? "Parar y guardar (↩)" : "Dictar")
        .accessibilityLabel(listening ? "Parar y guardar" : "Dictar")
        .accessibilityHint(listening ? "Guarda lo que has dicho" : "Habla y Nido lo apunta")
        .accessibilityAddTraits(.isButton)
    }

    /// Pick the orb and its colour.
    private var orbMenu: some View {
        Menu {
            Picker("Orbe", selection: $styleRaw) {
                ForEach(OrbStyle.allCases) { Text($0.name).tag($0.rawValue) }
            }
            .pickerStyle(.inline)
            Divider()
            Picker("Color", selection: $tintRaw) {
                ForEach(OrbTint.allCases) { Text($0.name).tag($0.rawValue) }
            }
            .pickerStyle(.inline)
            .disabled(style.dotted == nil)
        } label: {
            Image(systemName: "circle.hexagongrid")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(Circle().fill(Color.white.opacity(0.12)))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .environment(\.colorScheme, .dark)
        .help("Elegir el orbe")
        .accessibilityLabel("Elegir el orbe")
    }
}

/// Draws the chosen orb. Dotted orbs speed up while you talk and switch to «Compone» while saving.
struct OrbView: View {
    var style: OrbStyle
    var tint: OrbTint
    var level: CGFloat
    var listening: Bool
    var saving: Bool

    var body: some View {
        switch style {
        case .aura: AuraOrb(level: level, listening: listening, size: 150)
        case .bird: BirdOrb(level: level, listening: listening)
        case .pearl: PearlOrb(level: level, listening: listening)
        case .rings: RingsOrb(level: level, listening: listening)
        case .petals: PetalsOrb(level: level, listening: listening)
        default: dottedOrNido
        }
    }

    @ViewBuilder private var dottedOrNido: some View {
        if let state = style.dotted {
            let shown: OrbState = saving ? .composing : state
            ZStack {
                Circle().fill(Theme.lavender.opacity(listening ? 0.16 : 0.06)).blur(radius: 22)
                Rectangle()
                    .fill(tint.fill)
                    .mask(ThinkingOrb(state: shown, size: .px64, theme: .dark,
                                      speed: listening ? 1.6 : 0.8, displaySize: 150))
            }
            .scaleEffect(listening ? 1 + level * 0.1 : 1)
            .animation(.easeOut(duration: 0.12), value: level)
        } else {
            Orb(level: level, active: listening)
        }
    }
}

/// A soft sphere in Nido's three colours. It slowly turns, and breathes with your voice.
struct Orb: View {
    var level: CGFloat
    var active: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !active)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let angle = Angle(radians: active ? t * 0.9 : 0)
            ZStack {
                // A quiet halo, never brighter than a quarter.
                Circle()
                    .fill(Theme.lavender.opacity(active ? 0.22 : 0.10))
                    .blur(radius: 18)
                    .scaleEffect(1.05 + level * 0.25)
                Circle()
                    .fill(AngularGradient(colors: [Theme.lavender, Theme.sand, Theme.mint, Theme.lavender],
                                          center: .center, angle: angle))
                    .blur(radius: 10)
                    .clipShape(Circle())
                // Light from above, shade below: soft depth, no gloss.
                Circle()
                    .fill(RadialGradient(colors: [Color.white.opacity(0.55), .clear],
                                         center: UnitPoint(x: 0.38, y: 0.28), startRadius: 2, endRadius: 60))
                Circle()
                    .fill(LinearGradient(colors: [.clear, Color.black.opacity(0.18)], startPoint: .center, endPoint: .bottom))
                Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
            }
            .scaleEffect(active ? 1 + level * 0.12 : 1)
            .animation(.easeOut(duration: 0.12), value: level)
        }
    }
}


/// Hover lifts the orb a little, a press pushes it in.
struct OrbPressStyle: ButtonStyle {
    var hovering: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : (hovering ? 1.04 : 1))
            .brightness(configuration.isPressed ? -0.06 : (hovering ? 0.04 : 0))
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.15), value: hovering)
    }
}

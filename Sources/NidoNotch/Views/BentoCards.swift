import SwiftUI

// Small cards for the bento: Foco and Bloc share the bottom-right corner.

/// Foco, compact: the time in Doto on the left, start/pause on the right.
/// Tap the time (or the pencil) to change how long the focus lasts.
struct FocusMini: View {
    @ObservedObject var focus: FocusTimer
    /// Shared with the toolbar, so its «volver» button also closes the editor.
    @Binding var editing: Bool

    private var minutes: Int { Int(focus.length / 60) }
    private let presets = [15, 25, 45, 60]
    private var toggleLabel: String {
        switch focus.state {
        case .running: return "Pausar"
        case .paused: return "Reanudar"
        case .ready, .finished: return "Empezar"
        }
    }

    var body: some View {
        CardBackground(color: Theme.cardFocus, foreground: Theme.text) {
            VStack(alignment: .leading, spacing: 0) {
                CardHeader(icon: "timer", title: "Foco", foreground: Theme.text) {
                    if editing {
                        Button("Listo") { withAnimation(.easeOut(duration: 0.15)) { editing = false } }
                            .buttonStyle(.nido)
                            .font(.system(size: 12, weight: .semibold))
                            .padding(.horizontal, 10).frame(height: 24)
                            .background(Capsule().fill(Theme.ink))
                            .foregroundStyle(Theme.textInverse)
                    } else if focus.isActive {
                        Button { focus.stop() } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "stop.fill").font(.system(size: 8, weight: .semibold))
                                Text("Parar").font(.system(size: 11, weight: .semibold))
                            }
                            .foregroundStyle(Theme.text)
                            .padding(.horizontal, 7).frame(height: 26)
                            .background(Capsule().fill(Theme.ink.opacity(0.09)))
                        }
                        .buttonStyle(.nido)
                        .help("Terminar la sesión y volver a la duración elegida")
                        .accessibilityLabel("Parar temporizador")
                    } else {
                        Button { withAnimation(.easeOut(duration: 0.15)) { editing = true } } label: {
                            Image(systemName: "pencil").font(.system(size: 12, weight: .semibold))
                                .frame(width: 24, height: 24)
                                .background(Circle().fill(Color.white.opacity(0.45)))
                        }
                        .buttonStyle(.nido)
                        .help("Cambiar la duración")
                    }
                }
                .padding(.bottom, CardMetrics.headerGap)

                if editing { editor } else { timer }
            }
            .padding(CardMetrics.inset)
        }
    }

    private var timer: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 10) {
                Button {
                    if focus.state != .running { withAnimation(.easeOut(duration: 0.15)) { editing = true } }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(focus.label)
                            .font(Theme.dots(30, .black))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text(focus.taskTitle ?? focus.statusLabel)
                            .font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.textSecondary).lineLimit(1)
                    }
                }
                .buttonStyle(.nido)
                .help(focus.state == .running ? "Tiempo que queda" : "Haz clic para cambiar la duración")
                Spacer(minLength: 0)
                Button { focus.toggle() } label: {
                    Image(systemName: focus.state == .running ? "pause.fill" : "play.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.textInverse)
                        .frame(width: 42, height: 42)
                        .background(Circle().fill(Theme.ink))
                }
                .buttonStyle(.nido)
                .help(toggleLabel)
                .accessibilityLabel(toggleLabel)
            }
            Spacer(minLength: 0)
            HStack(spacing: 10) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.ink.opacity(0.12))
                        Capsule().fill(Theme.ink.opacity(0.55)).frame(width: geo.size.width * focus.progress)
                    }
                }
                .frame(height: 3)
                if focus.isActive {
                    Button("+5 min") { focus.addFive() }
                        .buttonStyle(.nido)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.text)
                        .fixedSize()
                        .frame(height: 24)
                        .help("Añadir cinco minutos a esta sesión")
                }
            }
        }
    }

    /// − 25 min +, and quick choices underneath.
    private var editor: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                step("minus", "Menos tiempo") { focus.setLength(minutes: max(5, minutes - 5)) }
                Text("\(minutes) min")
                    .font(Theme.text(21, .semibold))
                    .monospacedDigit()
                    .frame(maxWidth: .infinity)
                    .contentTransition(.numericText())
                step("plus", "Más tiempo") { focus.setLength(minutes: min(180, minutes + 5)) }
            }
            HStack(spacing: 6) {
                ForEach(presets, id: \.self) { m in
                    Button { focus.setLength(minutes: m) } label: {
                        Text("\(m)")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(m == minutes ? Theme.textInverse : Theme.text)
                            .frame(maxWidth: .infinity).frame(height: 24)
                            .background(Capsule().fill(m == minutes ? Theme.ink : Color.white.opacity(0.45)))
                    }
                    .buttonStyle(.nido)
                    .accessibilityLabel("\(m) minutos")
                    .accessibilityAddTraits(m == minutes ? [.isButton, .isSelected] : .isButton)
                }
            }
        }
    }

    private func step(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 12, weight: .bold))
                .frame(width: 28, height: 28)
                .background(Circle().fill(Color.white.opacity(0.55)))
        }
        .buttonStyle(.nido)
        .help(label)
        .accessibilityLabel(label)
    }
}

/// Bloc, compact: a few lines and the ⌘↩ shortcut.
struct NoteMini: View {
    @ObservedObject var store: NidoStore

    var body: some View {
        CardBackground(color: Theme.cardNote) {
            VStack(alignment: .leading, spacing: CardMetrics.headerGap - 6) {
                CardHeader(icon: "pencil", title: "Bloc") {
                    Button { store.blocLineToTask() } label: {
                        Text("⌘↩ a tarea").font(.system(size: 12, weight: .semibold))
                    }
                    .buttonStyle(.nido)
                    .foregroundStyle(Theme.textSecondary)
                    .help("Convierte la última línea en tarea")
                }
                TextEditor(text: $store.note)
                    .onKeyPress(.return, phases: .down) { press in
                        guard press.modifiers.contains(.command) else { return .ignored }
                        store.blocLineToTask()
                        return .handled
                    }
                    .font(Theme.text(14, .regular))
                    .scrollContentBackground(.hidden)
                    .scrollIndicators(.never)
                    .foregroundStyle(Theme.text)
                    .overlay(alignment: .topLeading) {
                        if store.note.isEmpty {
                            Text("Apunta lo que sea…").font(Theme.text(14, .regular)).foregroundStyle(Theme.placeholder)
                                .padding(.leading, 5).allowsHitTesting(false)
                        }
                    }
            }
            .padding(CardMetrics.inset)
        }
    }
}

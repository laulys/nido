import AppKit
import SwiftUI

/// The open notch: toolbar on top, four cards (or the clips tray) below.
struct OpenView: View {
    @ObservedObject var vm: NotchViewModel
    @ObservedObject var store: NidoStore

    var body: some View {
        if vm.mode == .dropping {
            // Just the card to drop on, under the notch.
            DropZone(targeted: vm.dropTargeted, look: vm.look)
                .frame(height: 236)
                .padding(.top, vm.notchSize.height + 10)
                .padding(.horizontal, 20)
                .frame(width: vm.dropSize.width, height: vm.dropSize.height, alignment: .top)
        } else if vm.showDespierto && vm.mode == .open {
            DespiertoCompact(model: store.despierto, notchWidth: vm.notchSize.width,
                          back: { withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) { vm.showDespierto = false } },
                          close: { vm.close() })
                .frame(width: vm.despiertoSize.width, height: vm.despiertoSize.height, alignment: .top)
        } else {
            full
        }
    }

    private var full: some View {
        VStack(spacing: 12) {
            toolbar.zIndex(1)
            Group {
                if vm.showMirror {
                    MirrorPanel(calendar: store.calendar)
                } else if vm.showCalendar {
                    CalendarPanel(calendar: store.calendar, day: $vm.calendarDay, editing: $vm.editingEvent,
                                  editID: vm.calendarEditID)
                } else if vm.showClips {
                    ClipsView(store: store)
                } else if vm.page == .canvas {
                    CanvasView(canvas: store.canvas)
                } else if vm.page == .customize {
                    CustomizeView(workspace: store.workspace, focus: store.focus,
                                  calendar: store.calendar, reminders: store.reminders)
                } else {
                    // Bento in the order chosen in Personalizar. By default: Hoy and Voz tall;
                    // on the right, Calendario wide over Foco and Bloc.
                    BentoLayout(workspace: store.workspace) { card in cardView(card) }
                    .overlay {
                        // First «¿Lo apunto así?», then the note flies to where it was saved.
                        if let pending = store.pendingVoice {
                            ZStack {
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .fill(Color.black.opacity(0.45))
                                ConfirmNote(draft: pending,
                                            save: { store.confirmPending($0) },
                                            discard: { store.discardPending() })
                                    .id(pending.text)
                            }
                            .transition(.opacity.combined(with: .scale(scale: 0.92)))
                        }
                    }
                    .animation(.spring(response: 0.35, dampingFraction: 0.8), value: store.pendingVoice == nil)
                }
            }
            .frame(height: 300)
        }
        .padding(.top, 14)
        .padding(.horizontal, 20)
        .frame(width: vm.openSize.width, height: vm.openSize.height, alignment: .top)
    }

    @ViewBuilder private func cardView(_ card: CardKind) -> some View {
        switch card {
        case .hoy: TasksCard(store: store, reminders: store.reminders)
        case .voz: VoiceCard(voice: store.voice)
        case .calendario:
            CalendarCard(calendar: store.calendar, wide: true, openDay: { day in
                vm.calendarEditID = nil
                vm.calendarDay = day
                vm.showCalendar = true
            }, openEvent: { ev in
                vm.calendarEditID = ev.id
                vm.calendarDay = ev.start
                vm.showCalendar = true
            })
        case .foco: FocusMini(focus: store.focus, editing: $vm.focusEditing)
        case .bloc: NoteMini(store: store)
        }
    }

    // MARK: Toolbar

    private var toolbar: some View {
        HStack(spacing: 10) {
            if vm.inSubview {
                // The same «volver» as the Spotify view: a small round button, top left, then the name.
                Button { withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) { vm.goBack() } } label: {
                    Image(systemName: "square.grid.2x2").font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Color.white.opacity(0.12)))
                }
                .buttonStyle(.nido)
                .help("Volver a todo")
                .accessibilityLabel("Volver a todo")
                // In the bird's place, so nothing else in the toolbar moves.
                .frame(width: 44, height: 44, alignment: .leading)
            } else {
                NidoMark().fill(Theme.textInverse)
                    .frame(width: 26, height: 26)
                    .frame(width: 44, height: 44)
                    .accessibilityLabel("Nido")
            }
            // Espejo: its own button beside the app, so it is easy to find before a call.
            Button { vm.showMirror.toggle() } label: {
                HandMirrorIcon()
                    .foregroundStyle(vm.showMirror ? Theme.ink : .white)
                    .frame(width: 15, height: 21)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(vm.showMirror ? Theme.pearl : Theme.pearl.opacity(0.10)))
            }
            .buttonStyle(.nido)
            .help("Espejo: mírate antes de una reunión")
            .accessibilityLabel("Espejo")
            HStack(spacing: 4) {
                ToolButton(symbol: "paperclip", help: "Añadir archivos a Clips") { attach() }
                ToolButton(symbol: "viewfinder", help: "Hacer una captura (va a Clips)") {
                    vm.close()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { store.takeScreenshot() }
                }
                ToolButton(symbol: "square.stack", help: "Clips", active: vm.showClips) { vm.showClips.toggle() }
                ToolButton(symbol: "calendar", help: "Calendario", active: vm.showCalendar) {
                    vm.calendarEditID = nil
                    vm.calendarDay = Date()
                    vm.showCalendar.toggle()
                }
                CupButton(despierto: store.despierto, awake: store.awake, active: vm.showDespierto) {
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) { vm.showDespierto.toggle() }
                }
            }
            .padding(4)
            .background(Capsule().fill(Color.white.opacity(0.12)))

            Spacer(minLength: vm.notchSize.width + 24)


            // Espacio · Personalizar, like a segmented control.
            HStack(spacing: 2) {
                tab("Tu nido", .space)
                tab("Lienzo", .canvas)
                tab("Personalizar", .customize)
            }
            .padding(4)
            .background(Capsule().fill(Color.white.opacity(0.12)))

            Button { vm.close() } label: {
                Image(systemName: "xmark").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Color.white.opacity(0.12)))
            }
            .buttonStyle(.nido)
            .help("Cerrar")
            .accessibilityLabel("Cerrar")
        }
        .frame(height: 44)
    }

    private func tab(_ title: String, _ page: NotchViewModel.Page) -> some View {
        let on = vm.page == page && !(page == .space && vm.inSubview)
        return Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                vm.goBack()
                vm.page = page
            }
        } label: {
            Text(title).font(.system(size: 14, weight: .semibold))
                .foregroundStyle(on ? Theme.ink : .white.opacity(0.8))
                .padding(.horizontal, 14).frame(height: 32)
                .background(Capsule().fill(on ? Theme.pearl : .clear))
                .contentShape(Capsule())
        }
        .buttonStyle(.nido)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }

    private func attach() {
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        if panel.runModal() == .OK {
            store.addClips(panel.urls)
            vm.showClips = true
        }
    }

}

/// Despierto in the toolbar: the coffee cup. Sand and steaming while the Mac is kept awake.
struct CupButton: View {
    @ObservedObject var despierto: DespiertoModel
    @ObservedObject var awake: AwakeManager
    var active: Bool
    let action: () -> Void
    var body: some View {
        let on = despierto.isAwake || awake.isOn
        ToolButton(symbol: on ? "cup.and.saucer.fill" : "cup.and.saucer",
                   help: on ? "Despierto: activado" : "Despierto", active: active,
                   tint: on ? Theme.sand : .white, action: action)
    }
}

struct ToolButton: View {
    let symbol: String
    var help: String = ""
    var active = false
    var tint: Color = Theme.textInverse
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(active ? Theme.ink : tint)
                .frame(width: 40, height: 36)
                .background(Capsule().fill(active ? Theme.pearl : Theme.pearl.opacity(hover ? 0.12 : 0)))
        }
        .buttonStyle(.nido)
        .help(help)
        .accessibilityLabel(help)
        .onHover { hover = $0 }
    }
}

/// Shown while a file is dragged over the notch.
struct DropZone: View {
    var targeted: Bool
    /// Where the bird looks (the pointer).
    var look: CGSize = CGSize(width: 0, height: 0.6)
    @State private var breathe = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        single
            .animation(.spring(response: 0.35, dampingFraction: 0.7), value: targeted)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { breathe = true }
            }
    }

    private var single: some View {
        RoundedRectangle(cornerRadius: 26, style: .continuous)
            .fill(Color.black.opacity(targeted ? 0.18 : 0.28))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(targeted ? Theme.sand.opacity(0.8) : Color.white.opacity(0.3),
                                  style: StrokeStyle(lineWidth: 1.5, dash: [8, 6]))
            )
            .overlay(
                HStack(spacing: 30) {
                    // The new bird: it watches what you bring and gets excited when it is over the nest.
                    ZStack {
                        BirdIcon(size: 100, look: look, excited: targeted, beakOpen: targeted ? 1 : 0.5)
                            .offset(y: targeted ? (breathe ? -6 : 0) : 0)
                    }
                    .frame(width: 140, height: 140)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(targeted ? "Suéltalo" : "Tráelo al lienzo")
                            .font(Theme.text(24, .semibold)).foregroundStyle(.white)
                        Text(targeted ? "Se queda en tu lienzo." : "Fotos, archivos, enlaces o texto.")
                            .font(Theme.text(15, .regular)).foregroundStyle(.white.opacity(0.65))
                    }
                    .frame(width: 300, alignment: .leading)
                }
            )
    }
}


/// A full-length mirror (macOS has no symbol for it): an arched glass with a flat bottom, two
/// diagonal glints and two small feet. Not a circle on a handle (magnifying glass) nor a capsule
/// on a stem (microphone).
struct HandMirrorIcon: View {
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let glass = CGRect(x: 0, y: 0, width: w, height: h * 0.88)
            let arch = UnevenRoundedRectangle(topLeadingRadius: w / 2, bottomLeadingRadius: w * 0.12,
                                              bottomTrailingRadius: w * 0.12, topTrailingRadius: w / 2,
                                              style: .continuous)
            ZStack {
                arch.stroke(lineWidth: 1.8)
                    .frame(width: glass.width, height: glass.height)
                    .position(x: glass.midX, y: glass.midY)
                Path { p in
                    p.move(to: CGPoint(x: w * 0.26, y: h * 0.5))
                    p.addLine(to: CGPoint(x: w * 0.66, y: h * 0.26))
                    p.move(to: CGPoint(x: w * 0.32, y: h * 0.68))
                    p.addLine(to: CGPoint(x: w * 0.62, y: h * 0.5))
                }
                .stroke(style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                Path { p in
                    p.move(to: CGPoint(x: w * 0.2, y: glass.maxY))
                    p.addLine(to: CGPoint(x: w * 0.12, y: h))
                    p.move(to: CGPoint(x: w * 0.8, y: glass.maxY))
                    p.addLine(to: CGPoint(x: w * 0.88, y: h))
                }
                .stroke(style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            }
        }
        .accessibilityHidden(true)
    }
}

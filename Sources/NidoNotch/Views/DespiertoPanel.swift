import SwiftUI

/// The cup: empty and still when normal; when awake it fills and steam rises in a slow loop
/// (still if the Mac asks to reduce motion).
struct SteamingCup: View {
    var awake: Bool
    var size: CGFloat = 74
    @State private var rise = false
    private var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    var body: some View {
        ZStack(alignment: .bottom) {
            // Steam.
            HStack(spacing: size * 0.19) {
                ForEach(0..<3, id: \.self) { i in
                    Capsule().fill(Color.white.opacity(0.55))
                        .frame(width: max(2, size * 0.05), height: size * 0.4)
                        .rotationEffect(.degrees(i == 1 ? -6 : 8))
                        .offset(y: rise ? -size * 0.19 : size * 0.08)
                        .opacity(awake ? (rise ? 0 : 0.85) : 0)
                        .animation(awake && !reduceMotion
                                   ? .easeOut(duration: 1.8).repeatForever(autoreverses: false).delay(Double(i) * 0.4)
                                   : .default, value: rise)
                }
            }
            .padding(.bottom, size * 1.4)
            Image(systemName: awake ? "cup.and.saucer.fill" : "cup.and.saucer")
                .font(.system(size: size, weight: .regular))
                .foregroundStyle(awake ? Theme.sand : .white.opacity(0.75))
                .contentTransition(.symbolEffect(.replace))
                .padding(.bottom, size * 0.16)
        }
        .onAppear { rise = true }
        .accessibilityHidden(true)
    }
}

/// Despierto as a small dark card under the notch (the panel shrinks to it): the steaming cup,
/// the state and countdown, the durations, «Volver a lo normal», battery and Claude Code in one
/// line each, and the QR to carry on from the phone.
struct DespiertoCompact: View {
    @ObservedObject var model: DespiertoModel
    var notchWidth: CGFloat
    let back: () -> Void
    let close: () -> Void
    private let durations: [(String, Int?)] = [("15 min", 15), ("30 min", 30), ("1 h", 60), ("2 h", 120), ("∞", nil)]
    @State private var choosingChat = false

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                circle("square.grid.2x2", help: "Volver a todo", action: back)
                Spacer(minLength: notchWidth)
                circle("xmark", help: "Cerrar", action: close)
            }
            card
        }
        .padding(.top, 6).padding(.horizontal, 12).padding(.bottom, 12)
    }

    private func circle(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 30, height: 30).background(Circle().fill(Color.white.opacity(0.12)))
        }
        .buttonStyle(.nido).help(help).accessibilityLabel(help)
    }

    private var card: some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        return ZStack(alignment: .topLeading) {
            shape.fill(LinearGradient(colors: [Color(hex: model.isAwake ? 0x2A2830 : 0x323138), Color(hex: 0x19181D)],
                                      startPoint: .top, endPoint: .bottom))
            if model.isAwake {
                shape.fill(RadialGradient(colors: [Theme.sand.opacity(0.2), .clear], center: UnitPoint(x: 0.12, y: 0.2),
                                          startRadius: 0, endRadius: 200))
            }
            GrainOverlay(shape: shape, amount: 0.13, blend: .screen)
            shape.strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
            VStack(alignment: .leading, spacing: 10) {
                // The cup and the state.
                HStack(alignment: .center, spacing: 12) {
                    SteamingCup(awake: model.isAwake, size: 30).frame(width: 56, height: 62)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text("Despierto").font(Theme.text(17, .semibold)).foregroundStyle(.white)
                            Text(model.isAwake ? "Activado" : "Normal")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(model.isAwake ? Theme.ink : .white.opacity(0.8))
                                .padding(.horizontal, 8).frame(height: 19)
                                .background(Capsule().fill(model.isAwake ? Theme.sand : Color.white.opacity(0.12)))
                        }
                        if model.isAwake, model.remaining != nil {
                            Text(model.countdown).font(Theme.dots(24, .black)).foregroundStyle(.white).monospacedDigit()
                        } else {
                            Text(model.isAwake ? "Sin límite: puedes cerrar la tapa." : "Actívalo y podrás cerrar la tapa.")
                                .font(.system(size: 12)).foregroundStyle(.white.opacity(0.7))
                        }
                    }
                    Spacer(minLength: 0)
                    if model.isAwake {
                        Button { model.stop() } label: {
                            Image(systemName: "moon.zzz").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.ink)
                                .frame(width: 32, height: 32).background(Circle().fill(Color.white.opacity(0.9)))
                        }
                        .buttonStyle(.nido)
                        .help("Volver a lo normal")
                        .accessibilityLabel("Volver a lo normal")
                    }
                }
                if model.isAwake, model.remaining != nil {
                    Capsule().fill(Color.white.opacity(0.12)).frame(height: 3)
                        .overlay(alignment: .leading) {
                            GeometryReader { g in Capsule().fill(Theme.sand).frame(width: g.size.width * model.progress, height: 3) }
                        }
                        .frame(height: 3)
                }
                // Durations.
                HStack(spacing: 5) {
                    ForEach(durations, id: \.0) { title, minutes in
                        let on = model.isAwake && model.chosenMinutes == minutes
                        Button { model.start(minutes: minutes) } label: {
                            Text(title).font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(on ? Theme.ink : .white)
                                .frame(maxWidth: .infinity).frame(height: 26)
                                .background(Capsule().fill(on ? Theme.sand : Color.white.opacity(0.12)))
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.nido)
                        .help(minutes.map { "Despierto durante \($0) minutos" } ?? "Despierto hasta que lo apagues")
                        .accessibilityLabel(minutes == nil ? "Sin límite" : title)
                    }
                }
                Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1)
                // Battery and Claude Code, one line each.
                line(icon: batteryIcon, text: batteryText)
                line(icon: "terminal", text: model.claudeCodeOpen
                     ? (model.isAwake ? "Claude Code seguirá trabajando con la tapa cerrada." : "Claude Code abierto: se parará si cierras la tapa.")
                     : "Claude Code cerrado.")
                // Phone.
                phone
                if let text = model.errorMessage ?? model.notice {
                    Text(text).font(.system(size: 11)).foregroundStyle(.white.opacity(0.7)).lineLimit(2)
                }
            }
            .padding(14)
            if choosingChat { chatList }
        }
    }

    /// Every chat connected to Remote Control, to pick one directly (the busy one first).
    private var chatList: some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        return ZStack(alignment: .topLeading) {
            shape.fill(Color(hex: 0x1F1E24).opacity(0.97))
            GrainOverlay(shape: shape, amount: 0.13, blend: .screen)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Elige el chat para el móvil").font(Theme.text(15, .semibold)).foregroundStyle(.white)
                    Spacer()
                    Button { withAnimation(.easeOut(duration: 0.15)) { choosingChat = false } } label: {
                        Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                            .frame(width: 26, height: 26).background(Circle().fill(Color.white.opacity(0.12)))
                    }
                    .help("Cerrar")
                    .accessibilityLabel("Cerrar")
                    .buttonStyle(.nido)
                }
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 4) {
                        ForEach(model.phoneSessions) { s in
                            let on = s.id == model.selectedSession?.id
                            Button {
                                model.selectedSessionID = s.id
                                withAnimation(.easeOut(duration: 0.15)) { choosingChat = false }
                            } label: {
                                HStack(spacing: 10) {
                                    Circle().fill(s.busy ? Theme.sand : Color.white.opacity(0.25)).frame(width: 7, height: 7)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(s.name).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                                        Text(s.busy ? "Trabajando ahora" : "En espera").font(.system(size: 11))
                                            .foregroundStyle(.white.opacity(0.55))
                                    }
                                    Spacer()
                                    if on { Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.sand) }
                                }
                                .padding(.horizontal, 10).frame(height: 42)
                                .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Color.white.opacity(on ? 0.12 : 0.05)))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.nido)
                        }
                    }
                }
            }
            .padding(14)
        }
        .transition(.opacity.combined(with: .scale(scale: 0.97)))
    }

    private func line(icon: String, text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon).font(.system(size: 12, weight: .medium)).frame(width: 18)
            Text(text).font(.system(size: 12)).lineLimit(1)
        }
        .foregroundStyle(.white.opacity(0.75))
    }

    private var batteryIcon: String {
        guard let b = model.battery else { return "powerplug" }
        if b.charging { return "battery.100percent.bolt" }
        return b.percent <= 20 ? "battery.25percent" : (b.percent <= 60 ? "battery.50percent" : "battery.75percent")
    }
    private var batteryText: String {
        guard let b = model.battery else { return "Enchufado." }
        if b.charging { return "Batería \(b.percent) % · cargando." }
        return "Batería \(b.percent) % · al \(DespiertoModel.lowBatteryLimit) % vuelve solo a lo normal."
    }

    @ViewBuilder private var phone: some View {
        if let session = model.selectedSession, let qr = QRCode.image(for: session.url) {
            HStack(spacing: 12) {
                Image(nsImage: qr).interpolation(.none).resizable()
                    .frame(width: 64, height: 64)
                    .padding(4).background(RoundedRectangle(cornerRadius: 8).fill(Color.white))
                    .accessibilityLabel("Código QR para abrir «\(session.name)» en el móvil")
                VStack(alignment: .leading, spacing: 2) {
                    Text("Sigue en el móvil").font(Theme.text(14, .semibold)).foregroundStyle(.white)
                    Text(session.name).font(.system(size: 11, weight: .medium)).foregroundStyle(.white.opacity(0.8)).lineLimit(1)
                    HStack(spacing: 10) {
                        Text(session.busy ? "Trabajando ahora" : "Escanéalo con la cámara")
                            .font(.system(size: 11)).foregroundStyle(.white.opacity(0.55))
                        if model.phoneSessions.count > 1 {
                            Button { withAnimation(.easeOut(duration: 0.15)) { choosingChat = true } } label: {
                                Label("Elegir chat", systemImage: "chevron.up.chevron.down")
                                    .font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.sand)
                            }
                            .buttonStyle(.nido)
                        }
                    }
                }
            }
        } else {
            HStack(spacing: 10) {
                Image(systemName: "iphone").font(.system(size: 14)).frame(width: 18)
                Text("Para seguir en el móvil, escribe /remote-control en Claude Code.")
                    .font(.system(size: 11)).lineLimit(2)
                Spacer(minLength: 0)
                Button { model.copyRemoteControlCommand() } label: {
                    Text("Copiar").font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.ink)
                        .padding(.horizontal, 10).frame(height: 24).background(Capsule().fill(Color.white.opacity(0.85)))
                }
                .buttonStyle(.nido)
            }
            .foregroundStyle(.white.opacity(0.75))
        }
    }
}

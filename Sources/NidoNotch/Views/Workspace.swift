import AppKit
import SwiftUI

/// The cards of the Espacio view.
enum CardKind: String, CaseIterable, Identifiable {
    case hoy, voz, calendario, foco, bloc

    var id: String { rawValue }
    var name: String {
        switch self {
        case .hoy: return "Hoy"
        case .voz: return "Voz"
        case .calendario: return "Calendario"
        case .foco: return "Foco"
        case .bloc: return "Bloc"
        }
    }
    var icon: String {
        switch self {
        case .hoy: return "list.bullet.circle"
        case .voz: return "waveform"
        case .calendario: return "calendar"
        case .foco: return "timer"
        case .bloc: return "pencil.line"
        }
    }
    /// Hoy and Voz stand full height; the others share a column.
    var isTall: Bool { self == .hoy || self == .voz }
}

/// Which cards show and in what order. Saved, and the Espacio view follows it.
final class Workspace: ObservableObject {
    static let defaultOrder: [CardKind] = [.hoy, .voz, .calendario, .foco, .bloc]

    @Published var order: [CardKind] { didSet { save() } }
    @Published var hidden: Set<CardKind> { didSet { save() } }

    init() {
        if DesignPreview.isActive {
            order = Self.defaultOrder
            hidden = []
            return
        }
        let d = UserDefaults.standard
        let saved = (d.string(forKey: "nido.cards.order") ?? "").split(separator: ",").compactMap { CardKind(rawValue: String($0)) }
        // Keep any card added in a later version.
        order = saved + Self.defaultOrder.filter { !saved.contains($0) }
        hidden = Set((d.string(forKey: "nido.cards.hidden") ?? "").split(separator: ",").compactMap { CardKind(rawValue: String($0)) })
    }

    var visible: [CardKind] { order.filter { !hidden.contains($0) } }

    func move(_ card: CardKind, to index: Int) {
        guard let from = order.firstIndex(of: card) else { return }
        var o = order
        o.remove(at: from)
        o.insert(card, at: max(0, min(index, o.count)))
        if o != order { order = o }
    }

    func reset() {
        order = Self.defaultOrder
        hidden = []
    }

    private func save() {
        guard !DesignPreview.isActive else { return }
        let d = UserDefaults.standard
        d.set(order.map(\.rawValue).joined(separator: ","), forKey: "nido.cards.order")
        d.set(hidden.map(\.rawValue).sorted().joined(separator: ","), forKey: "nido.cards.hidden")
    }
}

// MARK: - Personalizar

/// Settings as cards, in the same style as the bento: the cards themselves, Foco, and Nido.
struct CustomizeView: View {
    @ObservedObject var workspace: Workspace
    @ObservedObject var focus: FocusTimer
    @ObservedObject var calendar: CalendarModel
    @ObservedObject var reminders: RemindersModel

    var body: some View {
        HStack(spacing: CardMetrics.gap) {
            CardsSettings(workspace: workspace).frame(width: 420)
            FocusSettings(focus: focus)
            NidoSettings(calendar: calendar, reminders: reminders).frame(width: 300)
        }
    }
}

/// A settings row label: icon and name.
private struct RowLabel: View {
    let icon: String
    let title: String
    var foreground: Color = Theme.text
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 14, weight: .medium)).frame(width: 20)
            Text(title).font(Theme.text(15, .medium))
        }
        .foregroundStyle(foreground)
    }
}

/// Nido's own switch: ink when on, so it matches the cards (not the system blue).
struct NidoSwitch: View {
    @Binding var isOn: Bool
    var label: String
    var tint: Color = Theme.ink
    var body: some View {
        Toggle(label, isOn: $isOn)
            .toggleStyle(.switch)
            .controlSize(.small)
            .tint(tint)
            .labelsHidden()
            .accessibilityLabel(label)
    }
}

private struct SettingsRule: View {
    var body: some View {
        Rectangle()
            .fill(Theme.ink.opacity(0.1))
            .frame(height: 0.75)
            .padding(.vertical, 2)
    }
}

/// «Personaliza tu espacio»: show or hide each card, drag the handle to reorder.
struct CardsSettings: View {
    @ObservedObject var workspace: Workspace
    @State private var dragging: CardKind?
    @State private var dragOffset: CGFloat = 0
    private let rowH: CGFloat = 32

    var body: some View {
        CardBackground(color: Theme.cardCalendar) {
            VStack(alignment: .leading, spacing: 8) {
                CardHeader(icon: "rectangle.3.group", title: "Personaliza tu espacio")
                VStack(spacing: 0) {
                    ForEach(workspace.order) { card in
                        row(card)
                            .offset(y: dragging == card ? dragOffset : 0)
                            .zIndex(dragging == card ? 1 : 0)
                    }
                }
                HStack {
                    Text("Arrastra ≡ para ordenar. Las ocultas guardan su contenido.")
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.textSecondary)
                    Spacer()
                    Button("Restablecer") { withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { workspace.reset() } }
                        .buttonStyle(.nido)
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 10).frame(height: 24)
                        .background(Capsule().fill(Theme.ink.opacity(0.06)))
                }
                Spacer(minLength: 0)
            }
            .padding(CardMetrics.inset)
        }
    }

    private func row(_ card: CardKind) -> some View {
        let shown = !workspace.hidden.contains(card)
        return HStack(spacing: 10) {
            RowLabel(icon: card.icon, title: card.name, foreground: shown ? Theme.text : Theme.textSecondary)
            Spacer()
            NidoSwitch(isOn: Binding(get: { shown }, set: { on in
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                    if on { workspace.hidden.remove(card) } else { workspace.hidden.insert(card) }
                }
            }), label: "Mostrar \(card.name)")
            // The handle: drag it up or down. No pasteboard, so the notch never mistakes it for a file.
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 30, height: rowH)
                .contentShape(Rectangle())
                .onHover { inside in if inside { NSCursor.openHand.push() } else { NSCursor.pop() } }
                .gesture(
                    DragGesture(minimumDistance: 2)
                        .onChanged { g in
                            if dragging == nil { dragging = card }
                            dragOffset = g.translation.height
                            // Move as soon as it passes half a row.
                            let steps = Int((dragOffset / rowH).rounded())
                            if steps != 0, let i = workspace.order.firstIndex(of: card) {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                    workspace.move(card, to: i + steps)
                                }
                                dragOffset -= CGFloat(steps) * rowH
                            }
                        }
                        .onEnded { _ in
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) { dragOffset = 0 }
                            dragging = nil
                        }
                )
                .help("Arrastra para cambiar el orden")
                .accessibilityLabel("Mover \(card.name)")
                .accessibilityAction(named: "Subir") { if let i = workspace.order.firstIndex(of: card) { workspace.move(card, to: i - 1) } }
                .accessibilityAction(named: "Bajar") { if let i = workspace.order.firstIndex(of: card) { workspace.move(card, to: i + 1) } }
        }
        .frame(height: rowH)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(Theme.ink.opacity(dragging == card ? 0.06 : 0))
            .padding(.horizontal, -6))
    }
}

/// «Foco»: how long it lasts by default and whether it sounds at the end.
struct FocusSettings: View {
    @ObservedObject var focus: FocusTimer
    @AppStorage("nido.focus.sound") private var sound = true

    private var minutes: Int { Int(focus.length / 60) }

    var body: some View {
        CardBackground(color: Theme.cardFocus, foreground: Theme.text) {
            VStack(alignment: .leading, spacing: 12) {
                CardHeader(icon: "timer", title: "Foco", foreground: Theme.text)
                HStack {
                    Text("Duración").font(Theme.text(15, .medium))
                    Spacer()
                    HStack(spacing: 4) {
                        step("minus", help: "5 minutos menos") { focus.setLength(minutes: max(5, minutes - 5)) }
                        Text("\(minutes) min").font(.system(size: 14, weight: .semibold)).monospacedDigit().frame(minWidth: 56)
                        step("plus", help: "5 minutos más") { focus.setLength(minutes: min(180, minutes + 5)) }
                    }
                    .padding(3)
                    .background(Capsule().fill(Color.white.opacity(0.4)))
                }
                HStack {
                    Text("Sonido al terminar").font(Theme.text(15, .medium))
                    Spacer()
                    NidoSwitch(isOn: $sound, label: "Sonido al terminar", tint: Theme.ink)
                }
                Text("Es la duración con la que empieza Foco. Si está en marcha, se aplica a la siguiente.")
                    .font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .foregroundStyle(Theme.text)
            .padding(CardMetrics.inset)
        }
    }

    private func step(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 11, weight: .bold))
                .frame(width: 26, height: 26)
                .background(Circle().fill(Color.white.opacity(0.6)))
        }
        .buttonStyle(.nido)
        .help(help)
        .accessibilityLabel(help)
    }
}

/// «Nido»: avisos, opening behaviour, permissions and version, and quitting.
struct NidoSettings: View {
    @ObservedObject var calendar: CalendarModel
    @ObservedObject var reminders: RemindersModel
    @AppStorage("nido.alerts") private var alerts = true
    @AppStorage("nido.look") private var lookRaw = NidoLook.black.rawValue

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
    }

    var body: some View {
        CardBackground(color: Theme.cardTasks) {
            VStack(alignment: .leading, spacing: 9) {
                CardHeader(icon: "gearshape", title: "Nido")
                HStack {
                    Text("Fondo").font(Theme.text(15, .medium))
                    Spacer()
                    HStack(spacing: 0) {
                        lookChip("Negro", .black)
                        lookChip("Cristal", .glass)
                    }
                    .padding(3)
                    .background(Capsule().fill(Theme.ink.opacity(0.05)))
                }
                HStack {
                    Text("Avisos en el notch").font(Theme.text(15, .medium))
                    Spacer()
                    NidoSwitch(isOn: $alerts, label: "Avisos en el notch")
                }
                HStack {
                    Text("Abrir Nido").font(Theme.text(15, .medium))
                    Spacer()
                    Text("Clic en el personaje").font(Theme.text(12, .medium)).foregroundStyle(Theme.textSecondary)
                }
                SettingsRule()
                HStack {
                    Text("Permisos y versión").font(Theme.text(14, .semibold))
                    Spacer()
                    Text("v\(version)").font(Theme.text(12, .medium)).foregroundStyle(Theme.textSecondary)
                }
                VStack(alignment: .leading, spacing: 6) {
                    permission("calendar", "Calendario", calendar.access == .granted)
                    permission("checklist", "Recordatorios", reminders.access == .granted)
                }
                Spacer(minLength: 0)
                Button { NSApp.terminate(nil) } label: {
                    Text("Salir de Nido").font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 10).frame(height: 24)
                        .background(Capsule().fill(Theme.ink.opacity(0.06)))
                }
                .buttonStyle(.nido)
            }
            .foregroundStyle(Theme.text)
            .padding(CardMetrics.inset)
        }
    }

    private func lookChip(_ title: String, _ look: NidoLook) -> some View {
        let on = lookRaw == look.rawValue
        return Button { withAnimation(.easeOut(duration: 0.25)) { lookRaw = look.rawValue } } label: {
            Text(title).font(.system(size: 12, weight: .semibold))
                .foregroundStyle(on ? Theme.textInverse : Theme.textSecondary)
                .padding(.horizontal, 10).frame(height: 24)
                .background(Capsule().fill(on ? Theme.ink : .clear))
                .contentShape(Capsule())
        }
        .buttonStyle(.nido)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }

    private func permission(_ icon: String, _ name: String, _ on: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 12, weight: .medium))
            Text("\(name): \(on ? "activado" : "sin permiso")").font(.system(size: 12, weight: .medium))
        }
        .foregroundStyle(Theme.textSecondary)
    }
}

// MARK: - Espacio

/// Lays out the visible cards in their order. Hoy and Voz each take a full-height column;
/// Calendario, Foco and Bloc that come one after another share a column: Calendario wide on top,
/// Foco and Bloc side by side under it. The default order gives the bento as designed.
struct BentoLayout<Card: View>: View {
    @ObservedObject var workspace: Workspace
    @ViewBuilder var card: (CardKind) -> Card

    private struct Column: Identifiable {
        var cards: [CardKind]
        var id: String { cards.map(\.rawValue).joined(separator: "+") }
        var isTall: Bool { cards.count == 1 && cards[0].isTall }
    }

    private var columns: [Column] {
        var cols: [Column] = []
        for c in workspace.visible {
            if c.isTall {
                cols.append(Column(cards: [c]))
            } else if let last = cols.last, !last.isTall {
                cols[cols.count - 1].cards.append(c)
            } else {
                cols.append(Column(cards: [c]))
            }
        }
        return cols
    }

    var body: some View {
        let cols = columns
        let hasShared = cols.contains { !$0.isTall }
        HStack(spacing: CardMetrics.gap) {
            if cols.isEmpty {
                Text("Todas las tarjetas están ocultas. Muéstralas en Personalizar.")
                    .font(Theme.text(15, .regular)).foregroundStyle(Theme.textInverse)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            ForEach(cols) { col in
                if col.isTall {
                    let c = col.cards[0]
                    card(c).frame(width: hasShared ? (c == .hoy ? 280 : 230) : nil)
                        .frame(maxWidth: hasShared ? nil : .infinity)
                } else {
                    // A column without Calendario next to one with it stays narrow, so the calendar keeps its room.
                    let narrow = !col.cards.contains(.calendario)
                        && cols.contains { $0.cards.contains(.calendario) }
                    shared(col.cards).frame(width: narrow ? 260 : nil)
                }
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: workspace.visible)
    }

    @ViewBuilder private func shared(_ cards: [CardKind]) -> some View {
        let top = cards.first { $0 == .calendario }
        let small = cards.filter { $0 != .calendario }
        VStack(spacing: CardMetrics.gap) {
            if let top {
                card(top).frame(height: small.isEmpty ? nil : 150)
            }
            if !small.isEmpty {
                HStack(spacing: CardMetrics.gap) {
                    ForEach(small) { c in
                        card(c).frame(width: c == .foco && small.count > 1 ? 210 : nil)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .layoutPriority(top == nil ? 0 : 1)
    }
}

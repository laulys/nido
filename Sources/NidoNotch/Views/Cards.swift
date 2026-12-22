import AppKit
import SwiftUI

/// One set of measures for every card, so the bento reads as one piece.
enum CardMetrics {
    /// Consistent breathing room around each card's content.
    static let inset = EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16)
    /// Between the header and what follows.
    static let headerGap: CGFloat = 12
    /// Between cards, and between blocks inside a card.
    static let gap: CGFloat = 10
}

/// The same header on every card: icon, title, and an optional control on the right.
struct CardHeader<Trailing: View>: View {
    let icon: String
    let title: String
    var foreground: Color = Theme.text
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon).font(.system(size: 13, weight: .semibold)).frame(width: 16)
                .symbolRenderingMode(.monochrome)
                .foregroundStyle(foreground)
            Text(title).font(Theme.text(16, .semibold)).foregroundStyle(foreground).lineLimit(1)
            Spacer(minLength: 8)
            trailing
        }
        .frame(height: 26)
    }
}

extension CardHeader where Trailing == EmptyView {
    init(icon: String, title: String, foreground: Color = Theme.text) {
        self.init(icon: icon, title: title, foreground: foreground) { EmptyView() }
    }
}

/// A quiet surface shared by the workspace and settings cards.
struct CardBackground<Content: View>: View {
    let color: Color
    var foreground: Color = Theme.text
    @ViewBuilder let content: Content

    private let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
    @AppStorage("nido.look") private var lookRaw = NidoLook.black.rawValue
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let glass = lookRaw == NidoLook.glass.rawValue && !reduceTransparency
        ZStack(alignment: .top) {
            shape.fill(color.opacity(glass ? 0.96 : 1))
            shape.strokeBorder(foreground.opacity(0.1), lineWidth: 0.75)
            GrainOverlay(shape: shape)
            content
        }
        .foregroundStyle(foreground)
        .environment(\.colorScheme, color == Theme.ink ? .dark : .light)
    }
}

private let dayFormatter: DateFormatter = {
    let f = DateFormatter()
    f.locale = Locale(identifier: "es_ES")
    f.dateFormat = "EEE d MMM"
    return f
}()

private let timeFormatter: DateFormatter = {
    let f = DateFormatter()
    f.locale = Locale(identifier: "es_ES")
    f.dateFormat = "HH:mm"
    return f
}()

// MARK: - Hoy

/// One row in Hoy, whether it comes from Apple Reminders or from Nido's own list.
struct TodayRow: Identifiable {
    let id: String
    let title: String
    let detail: String?
    let important: Bool
    let done: Bool
    let toggle: () -> Void
    let remove: (() -> Void)?
    var reminder: RemindersModel.Item? = nil
}

struct TasksCard: View {
    @ObservedObject var store: NidoStore
    @ObservedObject var reminders: RemindersModel
    @State private var showDone = false
    @State private var draft = ""
    @State private var message: String? = nil
    @AppStorage("nido.hoy.sort") private var sortRaw = SortMode.time.rawValue

    enum SortMode: String, CaseIterable {
        case time = "Por hora", priority = "Por prioridad", list = "Por lista"
    }
    private var sort: SortMode { SortMode(rawValue: sortRaw) ?? .time }

    private var connected: Bool { reminders.access == .granted }

    private func sorted(_ items: [RemindersModel.Item]) -> [RemindersModel.Item] {
        let byTime: (RemindersModel.Item, RemindersModel.Item) -> Bool = {
            ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture)
        }
        switch sort {
        case .time: return items.sorted(by: byTime)
        case .priority: return items.sorted { $0.priorityRank != $1.priorityRank ? $0.priorityRank < $1.priorityRank : byTime($0, $1) }
        case .list: return items.sorted { $0.list != $1.list ? $0.list < $1.list : byTime($0, $1) }
        }
    }

    private func flash(_ text: String) {
        withAnimation { message = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { withAnimation { message = nil } }
    }

    /// Ordering tools: sort, plan the day, close the day.
    private var orderMenu: some View {
        Menu {
            Picker("Ordenar", selection: $sortRaw) {
                ForEach(SortMode.allCases, id: \.rawValue) { Text($0.rawValue).tag($0.rawValue) }
            }
            .pickerStyle(.inline)
            Divider()
            Button {
                let n = store.planDay()
                flash(n == 0 ? "No quedan huecos ni tareas sin hora." : "\(n) \(n == 1 ? "tarea colocada" : "tareas colocadas") en tus huecos.")
            } label: { Label("Planear el día", systemImage: "wand.and.stars") }
            .disabled(!connected)
            Button {
                let n = store.wrapUp()
                flash(n == 0 ? "Nada pendiente para mañana." : "\(n) \(n == 1 ? "tarea pasa" : "tareas pasan") a mañana.")
            } label: { Label("Cerrar el día", systemImage: "moon.stars") }
            .disabled(!connected)
        } label: {
            Image(systemName: "line.3.horizontal.decrease")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 26, height: 26)
                .background(Circle().fill(Theme.ink.opacity(0.06)))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .foregroundStyle(Theme.ink)
        .environment(\.colorScheme, .light)
        .fixedSize()
        .help("Ordenar, planear o cerrar el día")
    }

    private var todo: [TodayRow] {
        if connected {
            return sorted(reminders.todo).map { r in
                TodayRow(id: r.id, title: r.title, detail: detail(r), important: r.priorityRank == 0, done: false,
                         toggle: { reminders.setDone(r) }, remove: nil, reminder: r)
            }
        }
        let local = store.tasks.filter { !$0.done }
        return (sort == .priority ? local.sorted { $0.important && !$1.important } : local).map(localRow)
    }

    private var done: [TodayRow] {
        if connected {
            return reminders.done.map { r in
                TodayRow(id: r.id, title: r.title, detail: r.list, important: false, done: true,
                         toggle: { reminders.setDone(r, false) }, remove: nil)
            }
        }
        return store.tasks.filter(\.done).map(localRow)
    }

    private func localRow(_ t: TaskItem) -> TodayRow {
        TodayRow(id: t.id.uuidString, title: t.title, detail: t.detail, important: t.important, done: t.done,
                 toggle: { store.toggle(t) }, remove: { store.remove(t) })
    }

    private func detail(_ r: RemindersModel.Item) -> String? {
        guard let due = r.due else { return r.list.isEmpty ? nil : r.list }
        let time = r.hasTime ? timeFormatter.string(from: due) : "Hoy"
        let late = due < Calendar.current.startOfDay(for: DesignPreview.now) ? "Atrasada" : time
        return r.list.isEmpty ? late : "\(late) · \(r.list)"
    }

    var body: some View {
        CardBackground(color: Theme.cardTasks) {
            VStack(alignment: .leading, spacing: CardMetrics.gap) {
                CardHeader(icon: "checklist", title: "Hoy") {
                    Text(dayFormatter.string(from: DesignPreview.now).replacingOccurrences(of: ".", with: ""))
                        .font(.system(size: 12, weight: .medium))
                        .padding(.horizontal, 10).frame(height: 26)
                        .foregroundStyle(Theme.textSecondary)
                    orderMenu
                }
                .padding(.bottom, CardMetrics.headerGap - CardMetrics.gap)
                if let message {
                    Text(message).font(.system(size: 13, weight: .medium))
                        .padding(.horizontal, 12).frame(height: 30)
                        .background(Capsule().fill(Theme.ink.opacity(0.06)))
                        .transition(.opacity)
                } else {
                    segmented
                }
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 0) {
                        if reminders.access == .unknown {
                            Button { reminders.requestAccess() } label: {
                                Label("Conectar Recordatorios", systemImage: "checklist")
                                    .font(.system(size: 13, weight: .semibold))
                            }
                            .buttonStyle(PillButtonStyle(dark: true))
                            .padding(.bottom, 8)
                        }
                        ForEach(showDone ? done : todo) { row in
                            TaskRow(row: row, reminders: connected ? reminders : nil)
                        }
                        if (showDone ? done : todo).isEmpty {
                            Text(showDone ? "Aún nada hecho hoy." : "Nada pendiente. Bien.")
                                .font(Theme.text(15, .regular)).foregroundStyle(Theme.textSecondary).padding(.top, 8)
                        }
                    }
                }
                addField
            }
            .padding(CardMetrics.inset)
        }
    }

    private var segmented: some View {
        HStack(spacing: 0) {
            segment("Por hacer", todo.count, selected: !showDone) { showDone = false }
            segment("Hechas", done.count, selected: showDone) { showDone = true }
        }
        .padding(3)
        .background(Capsule().fill(Theme.ink.opacity(0.05)))
    }

    private func segment(_ title: String, _ n: Int, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text("\(title)  \(n)")
                .font(.system(size: 14, weight: selected ? .semibold : .medium))
                .foregroundStyle(selected ? Theme.textInverse : Theme.textSecondary)
                .padding(.horizontal, 12).frame(height: 26)
                .background(Capsule().fill(selected ? Theme.ink : .clear))
        }
        .buttonStyle(.nido)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    private var addField: some View {
        HStack(spacing: 10) {
            Image(systemName: "plus").font(.system(size: 15, weight: .medium))
            TextField(text: $draft, prompt: Text("")) { Text("Nueva tarea") }
                .textFieldStyle(.plain)
                .font(.system(size: 14))
                .foregroundStyle(Theme.text)
                .nidoPlaceholder("Añadir tarea…", show: draft.isEmpty, font: .system(size: 14))
                .onSubmit { store.addTask(draft); draft = "" }
            Button { store.voice.toggle(from: .tasks) } label: {
                Image(systemName: store.voice.state == .listening ? "mic.fill" : "mic")
                    .font(.system(size: 15)).opacity(0.8)
            }
            .buttonStyle(.nido)
            .help("Dictar una tarea")
        }
        .padding(.horizontal, 12).frame(height: 38)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.ink.opacity(0.12), lineWidth: 0.75))
    }
}

struct TaskRow: View {
    let row: TodayRow
    var reminders: RemindersModel? = nil
    @State private var leaving = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Button {
                // Tick, then let it go: a done task leaves «Por hacer».
                withAnimation(.easeOut(duration: 0.2)) { leaving = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { row.toggle() }
            } label: {
                ZStack {
                    Circle().strokeBorder(Theme.ink.opacity(0.55), lineWidth: 1.25)
                    if row.done || leaving {
                        Circle().fill(Theme.ink)
                        Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(Theme.textInverse)
                    }
                }
                .frame(width: 20, height: 20)
            }
            .buttonStyle(.nido)
            .accessibilityLabel(row.done ? "Marcar como pendiente" : "Marcar como hecha")
            VStack(alignment: .leading, spacing: 2) {
                Text(row.title).font(Theme.text(14, .regular)).foregroundStyle(Theme.text).lineLimit(1)
                    .strikethrough(row.done || leaving, color: Theme.ink.opacity(0.5))
                if row.important || row.detail != nil {
                    HStack(spacing: 6) {
                        if row.important { Image(systemName: "flag.fill").font(.system(size: 10)); Text("Alta") }
                        if let d = row.detail { Text(row.important ? "·  \(d)" : d) }
                    }
                    .font(.system(size: 11, weight: .regular)).foregroundStyle(Theme.textSecondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 8)
        .opacity(leaving && !row.done ? 0.4 : 1)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Theme.ink.opacity(0.08)).frame(height: 0.75)
        }
        .contextMenu {
            if let r = row.reminder, let reminders {
                Menu("Prioridad") {
                    Button("Alta") { reminders.setPriority(r, 1) }
                    Button("Media") { reminders.setPriority(r, 5) }
                    Button("Baja") { reminders.setPriority(r, 9) }
                    Button("Ninguna") { reminders.setPriority(r, 0) }
                }
                Menu("Mover a lista") {
                    ForEach(reminders.lists) { list in
                        Button(list.title) { reminders.move(r, toList: list.id) }
                    }
                }
                Button("Pasar a mañana") { reminders.moveToTomorrow(r) }
            }
            if let remove = row.remove { Button("Borrar", role: .destructive, action: remove) }
        }
    }
}

// MARK: - Foco

// MARK: - Bloc

// MARK: - Calendario

struct CalendarCard: View {
    @ObservedObject var calendar: CalendarModel

    private var week: [Date] {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        let start = cal.dateInterval(of: .weekOfYear, for: DesignPreview.now)?.start ?? DesignPreview.now
        return (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
    }

    /// Wide and short for the bento: the week on the left, the day's events on the right.
    var wide = false
    /// Opens the big calendar on a day.
    var openDay: (Date) -> Void = { _ in }
    /// Opens the big calendar on one event, ready to change it.
    var openEvent: (CalendarModel.Event) -> Void = { _ in }

    /// «Diciembre 2026».
    private var monthTitle: String {
        let month = DesignPreview.now.formatted(.dateTime.month(.wide).locale(Locale(identifier: "es_ES")))
        return month.prefix(1).uppercased() + month.dropFirst() + " " + String(Calendar.current.component(.year, from: DesignPreview.now))
    }

    var body: some View {
        CardBackground(color: Theme.cardCalendar) {
            Group {
                if wide {
                    VStack(alignment: .leading, spacing: CardMetrics.headerGap) {
                        CardHeader(icon: "calendar",
                                   title: monthTitle) {
                            Button { openDay(DesignPreview.now) } label: {
                                HStack(spacing: 4) {
                                    Text("Ver mes").font(.system(size: 12, weight: .semibold))
                                    Image(systemName: "arrow.up.left.and.arrow.down.right").font(.system(size: 10, weight: .bold))
                                }
                                .padding(.horizontal, 10).frame(height: 24)
                                .background(Capsule().fill(Theme.ink.opacity(0.06)))
                            }
                            .buttonStyle(.nido)
                        }
                        HStack(alignment: .top, spacing: 16) {
                            weekStrip.frame(width: 220)
                            Rectangle().fill(Theme.ink.opacity(0.12)).frame(width: 1)
                            content
                        }
                    }
                    .padding(CardMetrics.inset)
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        weekStrip
                        Rectangle().fill(Theme.ink.opacity(0.12)).frame(height: 1)
                        content
                        Spacer(minLength: 0)
                        footer
                    }
                    .padding(.top, 22).padding(.horizontal, 16).padding(.bottom, 16)
                }
            }
        }
        .onAppear { calendar.refresh() }
    }

    @ViewBuilder private var content: some View {
        switch calendar.access {
        case .granted: events
        case .denied: message("Nido no puede ver tu calendario. Actívalo en Ajustes del Sistema › Privacidad y seguridad › Calendarios.")
        case .unknown:
            VStack(alignment: .leading, spacing: 10) {
                message("Conecta Calendario para ver tu día aquí.")
                Button { calendar.requestAccess() } label: {
                    Text("Conectar").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.textInverse)
                        .padding(.horizontal, 14).frame(height: 30)
                        .background(Capsule().fill(Theme.ink))
                }
                .buttonStyle(.nido)
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Image(systemName: calendar.access == .granted ? "checkmark" : "calendar").font(.system(size: 11, weight: .semibold))
            Text(calendar.access == .granted ? "Conectado" : "Sin conectar").font(.system(size: 12, weight: .medium))
            Spacer()
            Button { calendar.refresh() } label: { Image(systemName: "arrow.clockwise").font(.system(size: 12)) }
                .buttonStyle(.nido).help("Actualizar el calendario").accessibilityLabel("Actualizar el calendario")
        }
        .foregroundStyle(Theme.textSecondary)
    }

    private var weekStrip: some View {
        let letters = ["L", "M", "X", "J", "V", "S", "D"]
        return HStack(spacing: 0) {
            ForEach(Array(week.enumerated()), id: \.offset) { i, day in
                let today = Calendar.current.isDate(day, inSameDayAs: DesignPreview.now)
                let dayNumber = Calendar.current.component(.day, from: day)
                let lit = calendar.highlight.map { Calendar.current.isDate($0, inSameDayAs: day) } ?? false
                Button { openDay(day) } label: {
                VStack(spacing: 4) {
                    Text(letters[i]).font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.textSecondary)
                    Text("\(dayNumber)")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(today ? Theme.textInverse : Theme.text)
                        .frame(width: 27, height: 27)
                        .background(Circle().fill(today ? Theme.ink : (lit ? Color.white.opacity(0.7) : .clear)))
                        .overlay(Circle().strokeBorder(Theme.ink.opacity(lit ? 0.8 : 0), lineWidth: 1.5))
                        .scaleEffect(lit ? 1.15 : 1)
                        .animation(.spring(response: 0.35, dampingFraction: 0.6), value: lit)
                    Circle().fill(Theme.ink.opacity(calendar.busyDays.contains(dayNumber) ? 0.5 : 0))
                        .frame(width: 4, height: 4)
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                }
                .buttonStyle(.nido)
                .help("Ver este día")
            }
        }
    }

    private var events: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 10) {
                if calendar.events.isEmpty {
                    message("Hoy no tienes nada en el calendario.")
                }
                ForEach(calendar.events) { ev in
                    let isNext = ev.id == calendar.next?.id
                    HStack(alignment: .top, spacing: 10) {
                        Text(timeFormatter.string(from: ev.start)).font(Theme.text(12, .medium)).monospacedDigit()
                            .frame(width: 42, alignment: .leading).padding(.top, 8)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(ev.title).font(Theme.text(15, .semibold)).lineLimit(1)
                            Text(subtitle(ev)).font(.system(size: 12))
                                .foregroundStyle(isNext ? Theme.textInverse : Theme.textSecondary).lineLimit(1)
                            if isNext, let url = ev.meetingURL {
                                Button { NSWorkspace.shared.open(url) } label: {
                                    Label("Unirse", systemImage: "video").font(.system(size: 14, weight: .semibold))
                                        .padding(.horizontal, 12).frame(height: 32)
                                        .background(Capsule().fill(Color.white.opacity(0.16)))
                                }
                                .buttonStyle(.nido).padding(.top, 4)
                            }
                        }
                        .foregroundStyle(isNext ? Theme.textInverse : Theme.ink)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(isNext ? Theme.ink : Color.white))
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { openEvent(ev) }
                    .help("Cambiar este evento")
                }
            }
        }
    }

    private func subtitle(_ ev: CalendarModel.Event) -> String {
        let minutes = Int(ev.start.timeIntervalSince(DesignPreview.now) / 60)
        let when: String
        if ev.start <= DesignPreview.now && ev.end > DesignPreview.now { when = "Ahora" }
        else if minutes > 0 && minutes < 60 { when = "En \(minutes) min" }
        else { when = "\(Int(ev.end.timeIntervalSince(ev.start) / 60)) min" }
        return ev.calendarName.isEmpty ? when : "\(when) · \(ev.calendarName)"
    }

    private func message(_ text: String) -> some View {
        Text(text).font(Theme.text(15, .regular)).foregroundStyle(Theme.textSecondary).fixedSize(horizontal: false, vertical: true)
    }
}

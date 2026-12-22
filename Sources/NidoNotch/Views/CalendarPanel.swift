import AppKit
import SwiftUI

/// The big calendar inside the panel: change month and year, tap any day, see its events.
/// Built from plain buttons (no pop-up pickers), so every click works inside the notch.
struct CalendarPanel: View {
    @ObservedObject var calendar: CalendarModel
    @Binding var day: Date
    /// True while the editor is open, so the notch does not close under the pointer.
    @Binding var editing: Bool

    @State private var month: Date
    @State private var draft: EventDraft?
    @State private var failed = false

    init(calendar: CalendarModel, day: Binding<Date>, editing: Binding<Bool> = .constant(false), editID: String? = nil) {
        self.calendar = calendar
        self._day = day
        self._editing = editing
        self._month = State(initialValue: day.wrappedValue)
        // Opened from an event in the Hoy view: straight to its editor.
        if let editID, let ev = calendar.events(on: day.wrappedValue).first(where: { $0.id == editID }), ev.editable {
            self._draft = State(initialValue: EventDraft(ev))
        }
    }
    private let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        c.locale = Locale(identifier: "es_ES")
        return c
    }()
    private let es = Locale(identifier: "es_ES")

    var body: some View {
        HStack(spacing: CardMetrics.gap) {
            CardBackground(color: Theme.cardCalendar) {
                VStack(alignment: .leading, spacing: 10) {
                    header
                    monthGrid
                }
                .padding(CardMetrics.inset)
            }
            .frame(width: 470)

            CardBackground(color: Theme.cardCalendar) {
                dayColumn.padding(CardMetrics.inset)
            }
        }
        .onChange(of: draft == nil) { _, closed in editing = !closed }
        .onAppear { editing = draft != nil }
        .onDisappear { editing = false }
    }

    // MARK: Header: year and month, back and forward

    private var header: some View {
        HStack(spacing: 6) {
            arrow("chevron.left.2", help: "Año anterior") { shift(.year, -1) }
            arrow("chevron.left", help: "Mes anterior") { shift(.month, -1) }
            Spacer(minLength: 4)
            Text(monthTitle(month)).font(Theme.text(17, .semibold))
            Spacer(minLength: 4)
            Button("Hoy") { month = DesignPreview.now; day = DesignPreview.now }
                .buttonStyle(.nido)
                .font(.system(size: 12, weight: .semibold))
                .padding(.horizontal, 10).frame(height: 24)
                .background(Capsule().fill(Theme.ink.opacity(0.06)))
            arrow("chevron.right", help: "Mes siguiente") { shift(.month, 1) }
            arrow("chevron.right.2", help: "Año siguiente") { shift(.year, 1) }
        }
        .frame(height: 26)
    }

    private func arrow(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 11, weight: .bold))
                .frame(width: 26, height: 26)
                .background(Circle().fill(Theme.ink.opacity(0.06)))
        }
        .buttonStyle(.nido)
        .help(help)
        .accessibilityLabel(help)
    }

    private func shift(_ unit: Calendar.Component, _ value: Int) {
        if let m = cal.date(byAdding: unit, value: value, to: month) { month = m }
        Diag.log("Calendario: mes \(monthTitle(month))")
    }

    private func monthTitle(_ d: Date) -> String {
        let name = d.formatted(.dateTime.month(.wide).locale(es))
        return name.prefix(1).uppercased() + name.dropFirst() + " " + String(cal.component(.year, from: d))
    }

    // MARK: The month, every day a button

    private var gridDays: [Date?] {
        guard let interval = cal.dateInterval(of: .month, for: month) else { return [] }
        let first = interval.start
        let lead = (cal.component(.weekday, from: first) - cal.firstWeekday + 7) % 7
        let count = cal.range(of: .day, in: .month, for: month)?.count ?? 30
        var cells: [Date?] = Array(repeating: nil, count: lead)
        cells += (0..<count).map { cal.date(byAdding: .day, value: $0, to: first) }
        while cells.count % 7 != 0 { cells.append(nil) }
        return cells
    }

    private var monthGrid: some View {
        let busy = calendar.busyDays(inMonthOf: month)
        let rows = gridDays.count / 7
        let cellH: CGFloat = rows > 5 ? 30 : 34
        return VStack(spacing: 4) {
            HStack(spacing: 0) {
                ForEach(["L", "M", "X", "J", "V", "S", "D"], id: \.self) { l in
                    Text(l).font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.textSecondary)
                        .frame(maxWidth: .infinity)
                }
            }
            ForEach(0..<rows, id: \.self) { r in
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { c in
                        let d = gridDays[r * 7 + c]
                        if let d {
                            dayCell(d, busy: busy.contains(cal.component(.day, from: d)), height: cellH)
                        } else {
                            Color.clear.frame(maxWidth: .infinity).frame(height: cellH)
                        }
                    }
                }
            }
        }
    }

    private func dayCell(_ d: Date, busy: Bool, height: CGFloat) -> some View {
        let selected = cal.isDate(d, inSameDayAs: day)
        let today = cal.isDate(d, inSameDayAs: DesignPreview.now)
        return Button { choose(d) } label: {
            VStack(spacing: 2) {
                Text("\(cal.component(.day, from: d))")
                    .font(.system(size: 13, weight: selected || today ? .bold : .medium))
                    .monospacedDigit()
                    .foregroundStyle(selected ? Theme.textInverse : Theme.text)
                    .frame(width: 28, height: 24)
                    .background(
                        Circle().fill(selected ? Theme.ink : .clear)
                            .overlay(Circle().strokeBorder(Theme.ink.opacity(today && !selected ? 0.7 : 0), lineWidth: 1.5))
                    )
                Circle().fill(Theme.ink.opacity(busy ? 0.5 : 0)).frame(width: 4, height: 4)
            }
            .frame(maxWidth: .infinity).frame(height: height)
            .contentShape(Rectangle())
        }
        .buttonStyle(.nido)
        .accessibilityLabel(d.formatted(date: .complete, time: .omitted))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    /// Picks a day; while an event is open in the editor, moves it there (keeping its time).
    private func choose(_ d: Date) {
        Diag.log("Calendario: día elegido \(d.formatted(date: .abbreviated, time: .omitted))")
        day = d
        if var dr = draft {
            let t = cal.dateComponents([.hour, .minute], from: dr.start)
            dr.start = cal.date(bySettingHour: t.hour ?? 9, minute: t.minute ?? 0, second: 0, of: d) ?? d
            draft = dr
        }
    }

    // MARK: The chosen day

    @ViewBuilder private var dayColumn: some View {
        if let draft {
            EventEditor(draft: Binding(get: { draft }, set: { self.draft = $0 }),
                        failed: failed,
                        save: save, delete: remove, cancel: closeEditor)
        } else {
            dayList
        }
    }

    private func openEditor(_ d: EventDraft) {
        Diag.log("Calendario: editor abierto (\(d.original == nil ? "nuevo" : "«\(d.title)»"))")
        failed = false
        draft = d
    }

    private func closeEditor() {
        draft = nil
        failed = false
    }

    private func save(_ d: EventDraft) {
        let title = d.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { failed = true; return }
        let ok: Bool
        if let ev = d.original {
            ok = calendar.update(ev, title: title, start: d.start, hasTime: d.hasTime, minutes: d.minutes)
        } else {
            ok = calendar.add(title: title, start: d.hasTime ? d.start : cal.startOfDay(for: d.start),
                              hasTime: d.hasTime, minutes: d.minutes)
        }
        if ok { day = d.start; month = d.start; closeEditor() } else { failed = true }
    }

    private func remove(_ d: EventDraft) {
        guard let ev = d.original else { closeEditor(); return }
        if calendar.delete(ev) { closeEditor() } else { failed = true }
    }

    private var dayList: some View {
        let evs = calendar.events(on: day)
        let title = day.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(es))
        return VStack(alignment: .leading, spacing: CardMetrics.headerGap) {
            CardHeader(icon: "calendar.day.timeline.left",
                       title: title.prefix(1).uppercased() + title.dropFirst()) {
                if calendar.access == .granted {
                    Button { openEditor(EventDraft(newOn: day)) } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus").font(.system(size: 10, weight: .bold))
                            Text("Añadir").font(.system(size: 12, weight: .semibold))
                        }
                        .padding(.horizontal, 10).frame(height: 24)
                        .background(Capsule().fill(Theme.ink.opacity(0.06)))
                    }
                    .buttonStyle(.nido)
                    .help("Añadir un evento este día")
                }
            }
            if calendar.access != .granted {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Conecta Calendario para ver tus eventos.").font(Theme.text(15, .regular))
                        .foregroundStyle(Theme.textSecondary)
                    Button { calendar.requestAccess() } label: {
                        Text("Conectar").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.textInverse)
                            .padding(.horizontal, 14).frame(height: 30)
                            .background(Capsule().fill(Theme.ink))
                    }
                    .buttonStyle(.nido)
                }
            } else if evs.isEmpty {
                Text("Nada este día. Pulsa «Añadir» para apuntar algo.").font(Theme.text(15, .regular))
                    .foregroundStyle(Theme.textSecondary)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(evs) { ev in eventRow(ev) }
                    }
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func eventRow(_ ev: CalendarModel.Event) -> some View {
        Button { if ev.editable { openEditor(EventDraft(ev)) } } label: {
            HStack(alignment: .top, spacing: 10) {
                Text(ev.isAllDay ? "Todo" : ev.start.formatted(.dateTime.hour().minute().locale(es)))
                    .font(Theme.text(12, .medium)).monospacedDigit().foregroundStyle(Theme.text)
                    .frame(width: 46, alignment: .leading).padding(.top, 9)
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(ev.title).font(Theme.text(15, .semibold)).foregroundStyle(Theme.text).lineLimit(1)
                        if !ev.calendarName.isEmpty {
                            Text(ev.calendarName).font(.system(size: 12)).foregroundStyle(Theme.textSecondary).lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                    Image(systemName: ev.editable ? "pencil" : "lock")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.nido)
        .help(ev.editable ? "Cambiar o borrar" : "Este calendario es solo de lectura")
    }
}

/// What the editor changes before saving: a new event, or a copy of one that exists.
struct EventDraft: Equatable {
    var original: CalendarModel.Event?
    var title: String
    var start: Date
    var hasTime: Bool
    var minutes: Int

    init(_ ev: CalendarModel.Event) {
        original = ev
        title = ev.title
        start = ev.start
        hasTime = !ev.isAllDay
        minutes = max(15, Int(ev.end.timeIntervalSince(ev.start) / 60))
        if ev.isAllDay { minutes = 60 }
    }

    /// A new event on a day: at the next full hour if it is today, otherwise at 10:00.
    init(newOn day: Date) {
        original = nil
        title = ""
        let cal = Calendar.current
        start = cal.isDate(day, inSameDayAs: DesignPreview.now) ? NidoStore.nextHour()
                                       : cal.date(bySettingHour: 10, minute: 0, second: 0, of: day) ?? day
        hasTime = true
        minutes = 60
    }

    static func == (a: EventDraft, b: EventDraft) -> Bool {
        a.original?.id == b.original?.id && a.title == b.title && a.start == b.start
            && a.hasTime == b.hasTime && a.minutes == b.minutes
    }
}

/// The editor in the right column: name, time, length, all day; Guardar, Borrar, Cancelar.
/// Every control is a plain button in the card, no pop-ups, so clicks land inside the notch.
struct EventEditor: View {
    @Binding var draft: EventDraft
    let failed: Bool
    let save: (EventDraft) -> Void
    let delete: (EventDraft) -> Void
    let cancel: () -> Void

    @State private var confirmDelete = false
    @FocusState private var nameFocused: Bool
    private let es = Locale(identifier: "es_ES")

    private var dayTitle: String {
        let t = draft.start.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(es))
        return t.prefix(1).uppercased() + t.dropFirst()
    }

    private var length: String {
        let h = draft.minutes / 60, m = draft.minutes % 60
        if h == 0 { return "\(m) min" }
        return m == 0 ? "\(h) h" : "\(h) h \(m)"
    }

    private func label(_ text: String) -> some View {
        Text(text).font(Theme.text(11, .semibold)).foregroundStyle(Theme.textSecondary)
    }

    private func roundButton(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 11, weight: .bold))
                .frame(width: 24, height: 24)
                .background(Circle().fill(Theme.ink.opacity(0.06)))
        }
        .buttonStyle(.nido)
        .help(help)
        .accessibilityLabel(help)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: draft.original == nil ? "plus" : "pencil").font(.system(size: 12, weight: .semibold))
                label(draft.original == nil ? "EVENTO NUEVO" : "CAMBIAR EVENTO")
                Spacer()
                Text(dayTitle).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.text)
            }

            TextField(text: $draft.title, prompt: Text("")) { Text("Nombre del evento") }
                .textFieldStyle(.plain)
                .foregroundStyle(Theme.text)
                .nidoPlaceholder("Nombre del evento", show: draft.title.isEmpty, font: Theme.text(17, .semibold))
                .font(Theme.text(17, .semibold))
                .focused($nameFocused)
                .padding(.horizontal, 10).frame(height: 34)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.ink.opacity(0.12), lineWidth: 0.75))
                .onSubmit { save(draft) }

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    if draft.hasTime {
                        label("HORA").frame(width: 64, alignment: .leading)
                        roundButton("minus", help: "15 minutos antes") { draft.start.addTimeInterval(-15 * 60) }
                        Text(draft.start.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute().locale(es)))
                            .font(.system(size: 15, weight: .medium)).monospacedDigit().frame(minWidth: 52)
                        roundButton("plus", help: "15 minutos después") { draft.start.addTimeInterval(15 * 60) }
                    } else {
                        Text("Sin hora").font(.system(size: 15, weight: .medium))
                    }
                    Spacer(minLength: 4)
                    Button { draft.hasTime.toggle() } label: {
                        Text("Todo el día").font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(draft.hasTime ? Theme.textSecondary : Theme.textInverse)
                            .padding(.horizontal, 10).frame(height: 24)
                            .background(Capsule().fill(draft.hasTime ? Color.white : Theme.ink))
                    }
                    .buttonStyle(.nido)
                    .accessibilityAddTraits(!draft.hasTime ? [.isButton, .isSelected] : .isButton)
                }
                if draft.hasTime {
                    HStack(spacing: 10) {
                        label("DURACIÓN").frame(width: 64, alignment: .leading)
                        roundButton("minus", help: "Más corto") { draft.minutes = max(15, draft.minutes - 15) }
                        Text(length).font(.system(size: 14, weight: .medium)).monospacedDigit().frame(minWidth: 52)
                        roundButton("plus", help: "Más largo") { draft.minutes += 15 }
                        Spacer(minLength: 0)
                    }
                }
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.ink.opacity(0.04)))

            Text(failed ? (draft.title.trimmingCharacters(in: .whitespaces).isEmpty ? "Ponle un nombre." : "No se pudo guardar en Calendario.")
                        : "Para cambiar el día, pulsa otro día en el mes.")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(failed ? Theme.text : Theme.textSecondary)

            Spacer(minLength: 0)

            HStack(spacing: 10) {
                if draft.original != nil {
                    Button { if confirmDelete { delete(draft) } else { confirmDelete = true } } label: {
                        Label(confirmDelete ? "Sí, borrar" : "Borrar", systemImage: "trash")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(confirmDelete ? Theme.textInverse : Theme.text)
                            .padding(.horizontal, 12).frame(height: 30)
                            .background(Capsule().fill(confirmDelete ? Theme.ink : Theme.ink.opacity(0.06)))
                    }
                    .buttonStyle(.nido)
                    .help("Borra este evento de Calendario")
                }
                Spacer()
                Button("Cancelar", action: cancel)
                    .buttonStyle(.nido)
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 12).frame(height: 30)
                    .keyboardShortcut(.cancelAction)
                Button { save(draft) } label: {
                    Label("Guardar", systemImage: "checkmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.textInverse)
                        .padding(.horizontal, 14).frame(height: 30)
                        .background(Capsule().fill(Theme.ink))
                }
                .buttonStyle(.nido)
                .keyboardShortcut(.defaultAction)
            }
        }
        .foregroundStyle(Theme.text)
        .onAppear {
            // The notch panel takes the keyboard so the name can be typed straight away.
            NSApp.windows.first { $0 is NotchPanel }?.makeKey()
            if draft.original == nil { DispatchQueue.main.async { nameFocused = true } }
        }
    }
}

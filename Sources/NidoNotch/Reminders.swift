import AppKit
import EventKit

/// Nido's tasks live in Apple Reminders, so they are the same on the Mac, the iPhone and the Watch.
/// Ticking one here ticks it everywhere; a reminder that comes due opens the notch.
final class RemindersModel: ObservableObject {
    struct Item: Identifiable, Equatable {
        let id: String
        let title: String
        let due: Date?
        let hasTime: Bool
        let done: Bool
        let list: String
        /// Apple's scale: 0 none, 1 high, 5 medium, 9 low.
        var priority: Int = 0
        var listID: String = ""

        var priorityRank: Int {
            switch priority { case 1...4: return 0; case 5: return 1; case 6...9: return 2; default: return 3 }
        }
        var priorityLabel: String? {
            switch priority { case 1...4: return "Alta"; case 5: return "Media"; case 6...9: return "Baja"; default: return nil }
        }
    }

    struct List: Identifiable, Hashable { let id: String; let title: String }

    enum Access { case unknown, granted, denied }

    @Published private(set) var access: Access = .unknown
    @Published private(set) var todo: [Item] = []
    @Published private(set) var done: [Item] = []
    /// A reminder that has just come due; the notch shows it.
    @Published var alert: Item? = nil
    /// The Reminders lists, used as projects.
    @Published private(set) var lists: [List] = []

    private lazy var store = EKEventStore()
    private var watcher: Timer?
    private var changeObserver: NSObjectProtocol?
    private var alerted = Set<String>()

    init() {
        if DesignPreview.isActive { access = .granted; refresh(); return }
        if Demo.isOn { access = .granted; start(); return }
        switch EKEventStore.authorizationStatus(for: .reminder) {
        case .fullAccess: access = .granted; start()
        case .denied, .restricted: access = .denied
        default: access = .unknown
        }
    }

    func requestAccess() {
        guard !DesignPreview.isActive else { return }
        store.requestFullAccessToReminders { [weak self] granted, _ in
            DispatchQueue.main.async {
                self?.access = granted ? .granted : .denied
                if granted { self?.start() }
            }
        }
    }

    private func start() {
        guard !DesignPreview.isActive else { return }
        syncNow()
        // Something changed in Reminders (on the iPhone, the Watch or the Mac): drop what this
        // store remembers and read everything again, so the notch shows the new version.
        // Added once, however many times access is granted.
        if changeObserver == nil {
            changeObserver = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { [weak self] _ in
                self?.store.reset()
                self?.refresh()
            }
        }
        watcher?.invalidate()
        watcher = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            self?.syncNow()
        }
    }

    /// For testing: writes each open reminder Nido shows, with its date, list and account.
    func logShown() {
        guard !DesignPreview.isActive else { return }
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm"
        for item in todo {
            let r = reminder(item)
            let due = item.due.map { f.string(from: $0) } ?? "sin fecha"
            Diag.log("Hoy muestra: «\(item.title)» · \(due) · lista \(item.list) · cuenta \(r?.calendar.source.title ?? "?") · hecho \(r?.isCompleted == true ? "sí" : "no") · cambiado \(r?.lastModifiedDate.map { f.string(from: $0) } ?? "?")")
        }
        let sources = store.sources.map { "\($0.title) (\($0.sourceType.rawValue))" }.joined(separator: ", ")
        Diag.log("Cuentas de Recordatorios en el Mac: \(sources)")
        let defaultID = store.defaultCalendarForNewReminders()?.calendarIdentifier
        let all = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
        store.fetchReminders(matching: all) { reminders in
            let rs = reminders ?? []
            var byList: [String: [EKReminder]] = [:]
            for r in rs { byList[r.calendar.calendarIdentifier, default: []].append(r) }
            for (id, list) in byList {
                let cal = list[0].calendar!
                let newest = list.compactMap(\.lastModifiedDate).max().map { f.string(from: $0) } ?? "?"
                let dated = list.filter { $0.dueDateComponents != nil }.count
                Diag.log("Lista «\(cal.title)» · cuenta \(cal.source.title) [\(cal.source.sourceIdentifier.suffix(6))]\(id == defaultID ? " · PRINCIPAL" : "") · \(list.count) por hacer (\(dated) con fecha) · último cambio \(newest)")
            }
        }
    }

    /// Asks iCloud for the latest (the Mac does not always fetch it while the Reminders app is
    /// closed) and reads the lists again. Runs every 15 s and whenever the notch opens.
    func syncNow() {
        if DesignPreview.isActive { refresh(); return }
        guard access == .granted else { return }
        if Demo.isOn { refresh(); return }
        store.refreshSourcesIfNecessary()
        refresh()
    }

    func refresh() {
        if DesignPreview.isActive {
            todo = DesignPreview.reminders
            done = DesignPreview.completedReminders
            lists = [List(id: "preview-work", title: "Trabajo"), List(id: "preview-ideas", title: "Ideas")]
            return
        }
        guard access == .granted else { return }
        if Demo.isOn {
            todo = [
                Item(id: "demo-1", title: "Enviar propuesta de logo", due: Demo.today(10), hasTime: true, done: false, list: "Trabajo", priority: 1),
                Item(id: "demo-2", title: "Llamar a Ana", due: Demo.today(17), hasTime: true, done: false, list: "Personal"),
                Item(id: "demo-3", title: "Comprar flores para la mesa", due: nil, hasTime: false, done: false, list: "Recordatorios"),
                Item(id: "demo-4", title: "Reservar mesa para el viernes", due: nil, hasTime: false, done: false, list: "Recordatorios"),
            ]
            done = [Item(id: "demo-5", title: "Revisar tipografías", due: nil, hasTime: false, done: true, list: "Trabajo")]
            lists = [List(id: "demo", title: "Recordatorios")]
            return
        }
        let cal = Calendar.current
        let startOfToday = cal.startOfDay(for: Date())
        let endOfToday = cal.date(byAdding: .day, value: 1, to: startOfToday)!
        let defaultList = store.defaultCalendarForNewReminders()
        lists = store.calendars(for: .reminder).map { List(id: $0.calendarIdentifier, title: $0.title) }

        let open = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
        store.fetchReminders(matching: open) { [weak self] reminders in
            // Today's and overdue reminders from every list, plus undated ones from the default list.
            let items = (reminders ?? []).filter { r in
                if let due = r.dueDateComponents?.date { return due < endOfToday }
                return r.calendar == defaultList
            }
            .map(Self.item)
            .sorted { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
            DispatchQueue.main.async {
                guard let self else { return }
                if self.todo != items, !self.todo.isEmpty {
                    Diag.log("Recordatorios actualizados: \(items.count) por hacer")
                }
                self.todo = items
                self.checkDue()
            }
        }
        let closed = store.predicateForCompletedReminders(withCompletionDateStarting: startOfToday, ending: Date(), calendars: nil)
        store.fetchReminders(matching: closed) { [weak self] reminders in
            let items = (reminders ?? []).map(Self.item)
            DispatchQueue.main.async { self?.done = items }
        }
    }

    private static func item(_ r: EKReminder) -> Item {
        let comps = r.dueDateComponents
        return Item(
            id: r.calendarItemIdentifier,
            title: r.title ?? "Sin título",
            due: comps?.date,
            hasTime: comps?.hour != nil,
            done: r.isCompleted,
            list: r.calendar?.title ?? "",
            priority: r.priority,
            listID: r.calendar?.calendarIdentifier ?? "")
    }

    private func reminder(_ item: Item) -> EKReminder? {
        guard !DesignPreview.isActive else { return nil }
        return store.calendarItem(withIdentifier: item.id) as? EKReminder
    }

    // MARK: Actions

    /// Adds a reminder to the default list. With a time it also rings on the iPhone.
    @discardableResult
    func add(_ title: String, due: Date? = nil, hasTime: Bool = true) -> Bool {
        guard !DesignPreview.isActive else { return false }
        guard access == .granted else { return false }
        let r = EKReminder(eventStore: store)
        r.title = title
        r.calendar = store.defaultCalendarForNewReminders()
        if let due { apply(due, withTime: hasTime, to: r) }
        do { try store.save(r, commit: true); refresh(); return true } catch { return false }
    }

    func setDone(_ item: Item, _ done: Bool = true) {
        guard let r = reminder(item) else { return }
        r.isCompleted = done
        try? store.save(r, commit: true)
        if alert?.id == item.id { alert = nil }
        refresh()
    }

    /// «En 10 min»: moves the reminder and its alarm forward.
    func snooze(_ item: Item, minutes: Int = 10) {
        guard let r = reminder(item) else { return }
        let next = Date().addingTimeInterval(TimeInterval(minutes * 60))
        r.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: next)
        r.alarms?.forEach { r.removeAlarm($0) }
        r.addAlarm(EKAlarm(absoluteDate: next))
        try? store.save(r, commit: true)
        alert = nil
        refresh()
    }

    // MARK: Ordering

    func setPriority(_ item: Item, _ priority: Int) {
        guard let r = reminder(item) else { return }
        r.priority = priority
        try? store.save(r, commit: true)
        refresh()
    }

    func move(_ item: Item, toList id: String) {
        guard let r = reminder(item), let list = store.calendar(withIdentifier: id) else { return }
        r.calendar = list
        try? store.save(r, commit: true)
        refresh()
    }

    /// Sets the day (and optionally the time) of a reminder; with a time it also gets an alarm.
    func setDue(_ item: Item, _ date: Date, withTime: Bool) {
        guard let r = reminder(item) else { return }
        apply(date, withTime: withTime, to: r)
        try? store.save(r, commit: true)
        refresh()
    }

    private func apply(_ date: Date, withTime: Bool, to r: EKReminder) {
        let units: Set<Calendar.Component> = withTime ? [.year, .month, .day, .hour, .minute] : [.year, .month, .day]
        r.dueDateComponents = Calendar.current.dateComponents(units, from: date)
        r.alarms?.forEach { r.removeAlarm($0) }
        if withTime { r.addAlarm(EKAlarm(absoluteDate: date)) }
    }

    func moveToTomorrow(_ item: Item) {
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
        if item.hasTime, let due = item.due {
            let t = Calendar.current.dateComponents([.hour, .minute], from: due)
            let d = Calendar.current.date(bySettingHour: t.hour ?? 9, minute: t.minute ?? 0, second: 0, of: tomorrow)!
            setDue(item, d, withTime: true)
        } else {
            setDue(item, tomorrow, withTime: false)
        }
    }

    /// «Planear el día»: gives each task without a time a slot between your events,
    /// most important first, 30 minutes each, from now until 20:00. Returns how many were placed.
    @discardableResult
    func planDay(busy: [(start: Date, end: Date)], minutes: Int = 30) -> Int {
        guard !DesignPreview.isActive else { return 0 }
        let cal = Calendar.current
        let now = Date()
        let dayEnd = cal.date(bySettingHour: 20, minute: 0, second: 0, of: now)!
        // Start at the next quarter hour.
        var cursor = cal.date(bySettingHour: cal.component(.hour, from: now), minute: 0, second: 0, of: now)!
        while cursor < now.addingTimeInterval(5 * 60) { cursor.addTimeInterval(15 * 60) }

        let toPlace = todo.filter { !$0.hasTime }.sorted { $0.priorityRank < $1.priorityRank }
        let length = TimeInterval(minutes * 60)
        var placed = 0
        var taken = busy + todo.compactMap { t in t.hasTime ? t.due.map { ($0, $0.addingTimeInterval(length)) } : nil }
        for item in toPlace {
            while cursor.addingTimeInterval(length) <= dayEnd,
                  let clash = taken.first(where: { $0.start < cursor.addingTimeInterval(length) && $0.end > cursor }) {
                cursor = max(cursor.addingTimeInterval(15 * 60), clash.end)
            }
            guard cursor.addingTimeInterval(length) <= dayEnd, let r = reminder(item) else { break }
            apply(cursor, withTime: true, to: r)
            try? store.save(r, commit: false)
            taken.append((cursor, cursor.addingTimeInterval(length)))
            cursor.addTimeInterval(length)
            placed += 1
        }
        try? store.commit()
        refresh()
        return placed
    }

    /// «Cerrar el día»: everything still open today moves to tomorrow. Returns how many moved.
    @discardableResult
    func wrapUp() -> Int {
        guard !DesignPreview.isActive else { return 0 }
        let cal = Calendar.current
        let tomorrow = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: Date()))!
        var moved = 0
        for item in todo where item.due != nil {
            guard let r = reminder(item) else { continue }
            if item.hasTime, let due = item.due {
                let t = cal.dateComponents([.hour, .minute], from: due)
                apply(cal.date(bySettingHour: t.hour ?? 9, minute: t.minute ?? 0, second: 0, of: tomorrow)!, withTime: true, to: r)
            } else {
                apply(tomorrow, withTime: false, to: r)
            }
            try? store.save(r, commit: false)
            moved += 1
        }
        try? store.commit()
        refresh()
        return moved
    }

    /// Completes the first open reminder whose title matches (used by Claude).
    func complete(matching title: String) -> String? {
        let needle = title.lowercased()
        guard let item = todo.first(where: { $0.title.lowercased() == needle })
            ?? todo.first(where: { $0.title.lowercased().contains(needle) }) else { return nil }
        setDone(item)
        return item.title
    }

    private func checkDue() {
        let now = Date()
        for item in todo where item.hasTime {
            guard let due = item.due, due <= now, now.timeIntervalSince(due) < 15 * 60 else { continue }
            let key = "\(item.id)|\(due.timeIntervalSince1970)"
            if alerted.insert(key).inserted {
                alert = item
                NSSound(named: "Glass")?.play()
                break
            }
        }
    }
}

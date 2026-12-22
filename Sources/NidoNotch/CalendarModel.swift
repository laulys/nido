import AppKit
import EventKit

/// Today's events from Apple Calendar (which also shows Google and Outlook accounts added to the Mac).
final class CalendarModel: ObservableObject {
    struct Event: Identifiable {
        let id: String
        let title: String
        let start: Date
        let end: Date
        let calendarName: String
        let isAllDay: Bool
        let meetingURL: URL?
        /// False for calendars you can only read (holidays, subscriptions, birthdays).
        var editable: Bool = true
    }

    @Published private(set) var access: Access = .unknown
    @Published private(set) var events: [Event] = []
    /// Days of this week that have something, for the dots under the week strip.
    @Published private(set) var busyDays: Set<Int> = []
    /// The day that just got a new event; the card lights it for a moment.
    @Published var highlight: Date? = nil

    enum Access { case unknown, granted, denied }

    private lazy var store = EKEventStore()

    init() {
        if DesignPreview.isActive { access = .granted; refresh(); return }
        if Demo.isOn { access = .granted; refresh(); return }
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess: access = .granted; refresh()
        case .denied, .restricted: access = .denied
        default: access = .unknown
        }
        NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged, object: store, queue: .main
        ) { [weak self] _ in self?.refresh() }
    }

    func requestAccess(then done: ((Bool) -> Void)? = nil) {
        guard !DesignPreview.isActive else { done?(false); return }
        store.requestFullAccessToEvents { [weak self] granted, _ in
            DispatchQueue.main.async {
                self?.access = granted ? .granted : .denied
                if granted { self?.refresh() }
                done?(granted)
            }
        }
    }

    func refresh() {
        if DesignPreview.isActive {
            events = DesignPreview.events
            busyDays = Set(events.map { DesignPreview.calendar.component(.day, from: $0.start) })
            return
        }
        if Demo.isOn {
            events = [
                Event(id: "demo-a", title: "Revisión de diseño", start: Demo.today(11), end: Demo.today(11, 30),
                      calendarName: "Trabajo", isAllDay: false, meetingURL: nil, editable: false),
                Event(id: "demo-b", title: "Café con Marta", start: Demo.today(16), end: Demo.today(16, 45),
                      calendarName: "Personal", isAllDay: false, meetingURL: nil, editable: false),
            ]
            let day = Calendar.current.component(.day, from: Date())
            busyDays = [day, day + 2]
            return
        }
        guard access == .granted else { return }
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        let end = cal.date(byAdding: .day, value: 1, to: start)!
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        // Which days of this week have something.
        var monday = Calendar(identifier: .gregorian)
        monday.firstWeekday = 2
        if let week = monday.dateInterval(of: .weekOfYear, for: Date()) {
            let weekEvents = store.events(matching: store.predicateForEvents(withStart: week.start, end: week.end, calendars: nil))
            busyDays = Set(weekEvents.map { Calendar.current.component(.day, from: $0.startDate) })
        }
        events = store.events(matching: predicate)
            .filter { !$0.isAllDay }
            .sorted { $0.startDate < $1.startDate }
            .map { ev in
                Event(
                    id: ev.eventIdentifier ?? UUID().uuidString,
                    title: ev.title ?? "Sin título",
                    start: ev.startDate,
                    end: ev.endDate,
                    calendarName: ev.calendar?.title ?? "",
                    isAllDay: ev.isAllDay,
                    meetingURL: Self.meetingURL(in: ev),
                    editable: ev.calendar?.allowsContentModifications ?? false)
            }
    }

    /// Adds an event to the default calendar. With a time it lasts an hour and alerts at the start;
    /// without one it is an all-day event.
    @discardableResult
    func add(title: String, start: Date, hasTime: Bool, minutes: Int = 60) -> Bool {
        guard !DesignPreview.isActive else { return false }
        guard access == .granted, let calendar = store.defaultCalendarForNewEvents else { return false }
        let ev = EKEvent(eventStore: store)
        ev.calendar = calendar
        ev.title = title
        ev.isAllDay = !hasTime
        ev.startDate = start
        ev.endDate = hasTime ? start.addingTimeInterval(TimeInterval(minutes * 60))
                             : Calendar.current.date(byAdding: .day, value: 1, to: start)!
        if hasTime { ev.addAlarm(EKAlarm(relativeOffset: 0)) }
        do {
            try store.save(ev, span: .thisEvent, commit: true)
            Diag.log("Calendario: añadido «\(title)»")
            refresh()
            highlight = start
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in self?.highlight = nil }
            return true
        } catch {
            NSLog("Nido: could not save event: \(error)")
            return false
        }
    }

    /// Every event of one day (all-day ones first), for the big calendar.
    func events(on day: Date) -> [Event] {
        if DesignPreview.isActive { return events.filter { DesignPreview.calendar.isDate($0.start, inSameDayAs: day) } }
        guard access == .granted else { return [] }
        let cal = Calendar.current
        let start = cal.startOfDay(for: day)
        let end = cal.date(byAdding: .day, value: 1, to: start)!
        return store.events(matching: store.predicateForEvents(withStart: start, end: end, calendars: nil))
            .sorted { ($0.isAllDay ? 0 : 1, $0.startDate) < ($1.isAllDay ? 0 : 1, $1.startDate) }
            .map { ev in
                Event(id: ev.eventIdentifier ?? UUID().uuidString, title: ev.title ?? "Sin título",
                      start: ev.startDate, end: ev.endDate, calendarName: ev.calendar?.title ?? "",
                      isAllDay: ev.isAllDay, meetingURL: Self.meetingURL(in: ev),
                      editable: ev.calendar?.allowsContentModifications ?? false)
            }
    }

    /// The occurrence of an event on its day (a repeating event shares one id across days).
    private func find(_ event: Event) -> EKEvent? {
        let cal = Calendar.current
        let start = cal.startOfDay(for: event.start)
        let end = cal.date(byAdding: .day, value: 1, to: start)!
        return store.events(matching: store.predicateForEvents(withStart: start, end: end, calendars: nil))
            .first { $0.eventIdentifier == event.id }
    }

    /// Changes the name, day, time or length of one event (only this occurrence if it repeats).
    @discardableResult
    func update(_ event: Event, title: String, start: Date, hasTime: Bool, minutes: Int) -> Bool {
        guard !DesignPreview.isActive else { return false }
        guard access == .granted, let ev = find(event) else { return false }
        ev.title = title
        ev.isAllDay = !hasTime
        ev.startDate = hasTime ? start : Calendar.current.startOfDay(for: start)
        ev.endDate = hasTime ? start.addingTimeInterval(TimeInterval(minutes * 60))
                             : Calendar.current.date(byAdding: .day, value: 1, to: ev.startDate)!
        do {
            try store.save(ev, span: .thisEvent, commit: true)
            Diag.log("Calendario: cambiado «\(title)»")
            refresh()
            return true
        } catch {
            Diag.log("Calendario: no se pudo cambiar: \(error)")
            return false
        }
    }

    /// Deletes one event (only this occurrence if it repeats).
    @discardableResult
    func delete(_ event: Event) -> Bool {
        guard !DesignPreview.isActive else { return false }
        guard access == .granted, let ev = find(event) else { return false }
        do {
            try store.remove(ev, span: .thisEvent, commit: true)
            Diag.log("Calendario: borrado «\(event.title)»")
            refresh()
            return true
        } catch {
            Diag.log("Calendario: no se pudo borrar: \(error)")
            return false
        }
    }

    /// Days of a month that have at least one event.
    func busyDays(inMonthOf day: Date) -> Set<Int> {
        if DesignPreview.isActive {
            return Set(events.filter { DesignPreview.calendar.isDate($0.start, equalTo: day, toGranularity: .month) }
                .map { DesignPreview.calendar.component(.day, from: $0.start) })
        }
        guard access == .granted else { return [] }
        let cal = Calendar.current
        guard let month = cal.dateInterval(of: .month, for: day) else { return [] }
        let evs = store.events(matching: store.predicateForEvents(withStart: month.start, end: month.end, calendars: nil))
        return Set(evs.map { cal.component(.day, from: $0.startDate) })
    }

    /// The next event that has not finished yet.
    var next: Event? { events.first { $0.end > DesignPreview.now } }

    /// Finds a Meet, Zoom, Teams or FaceTime link in the event.
    private static func meetingURL(in event: EKEvent) -> URL? {
        if let url = event.url, isMeeting(url) { return url }
        let text = [event.location, event.notes].compactMap { $0 }.joined(separator: " ")
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        let matches = detector?.matches(in: text, range: NSRange(text.startIndex..., in: text)) ?? []
        return matches.compactMap(\.url).first(where: isMeeting)
    }

    private static func isMeeting(_ url: URL) -> Bool {
        let host = url.host ?? ""
        return ["meet.google.com", "zoom.us", "teams.microsoft.com", "facetime.apple.com"]
            .contains { host.hasSuffix($0) }
    }
}

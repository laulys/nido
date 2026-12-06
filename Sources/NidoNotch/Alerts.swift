import AppKit
import Combine

/// What drops out of the notch when something is due: a reminder from Recordatorios
/// or an event from Calendario that is starting.
struct NotchAlert: Identifiable, Equatable {
    enum Source { case reminder(RemindersModel.Item), event(CalendarModel.Event), preview }
    let id: String
    let title: String
    let time: Date?
    let source: Source

    static func == (a: NotchAlert, b: NotchAlert) -> Bool { a.id == b.id }
}

/// Watches Recordatorios and Calendario and shows one alert at a time in the notch.
/// «5 min» brings it back in five minutes, «Hecho» completes a reminder (an event just goes).
final class AlertCenter: ObservableObject {
    @Published private(set) var current: NotchAlert?

    /// Personalizar › «Avisos en el notch».
    static var enabled: Bool {
        get { UserDefaults.standard.object(forKey: "nido.alerts") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "nido.alerts") }
    }

    private let reminders: RemindersModel
    private let calendar: CalendarModel
    private var alertedEvents = Set<String>()
    private var timer: Timer?
    private var cancellables = Set<AnyCancellable>()

    init(reminders: RemindersModel, calendar: CalendarModel) {
        self.reminders = reminders
        self.calendar = calendar
        // Reminders already find their own due time; mirror them here.
        reminders.$alert.receive(on: RunLoop.main).sink { [weak self] item in
            guard let self else { return }
            if let item {
                guard Self.enabled else { reminders.alert = nil; return }
                self.show(NotchAlert(id: "r|" + item.id, title: item.title, time: item.due, source: .reminder(item)))
            } else if case .reminder = self.current?.source {
                self.current = nil
            }
        }.store(in: &cancellables)
        timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in self?.checkEvents() }
        RunLoop.main.add(timer!, forMode: .common)
    }

    func show(_ alert: NotchAlert) {
        guard current == nil || current == alert else { return }
        current = alert
        Diag.log("Aviso: «\(alert.title)»")
    }

    /// «5 min»: away now, back in five minutes.
    func snooze() {
        guard let a = current else { return }
        Diag.log("Aviso: 5 min «\(a.title)»")
        switch a.source {
        case .reminder(let item): reminders.snooze(item, minutes: 5)
        case .event, .preview:
            current = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 5 * 60) { [weak self] in self?.show(a) }
        }
        current = nil
    }

    /// «Hecho»: a reminder is completed; an event or a preview simply goes.
    func done() {
        guard let a = current else { return }
        Diag.log("Aviso: hecho «\(a.title)»")
        if case .reminder(let item) = a.source { reminders.setDone(item) }
        current = nil
    }

    /// Nobody touched it: it goes, and the reminder stays as it was.
    func dismiss() {
        guard let a = current else { return }
        if case .reminder = a.source { reminders.alert = nil }
        current = nil
    }

    /// Events that start now (within the last five minutes) and have not been shown yet.
    private func checkEvents() {
        guard Self.enabled, current == nil, calendar.access == .granted else { return }
        let now = Date()
        for ev in calendar.events(on: now) where !ev.isAllDay {
            guard ev.start <= now, now.timeIntervalSince(ev.start) < 5 * 60 else { continue }
            let key = "\(ev.id)|\(ev.start.timeIntervalSince1970)"
            guard alertedEvents.insert(key).inserted else { continue }
            show(NotchAlert(id: "e|" + key, title: ev.title, time: ev.start, source: .event(ev)))
            NSSound(named: "Glass")?.play()
            break
        }
    }
}

import AppKit
import Combine
import Foundation

/// Bridge for Claude: `nido-mcp` (the MCP server Claude Code runs) drops small JSON
/// commands into the inbox folder; Nido carries them out and keeps `state.json` up to date
/// so Claude can read the day's tasks.
final class Inbox {
    static var folder: URL {
        let dir = NidoStore.folder.appendingPathComponent("inbox", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static var stateFile: URL { NidoStore.folder.appendingPathComponent("state.json") }

    private let store: NidoStore
    private var timer: Timer?
    private var cancellables = Set<AnyCancellable>()

    init(store: NidoStore) {
        self.store = store
        timer = Timer.scheduledTimer(withTimeInterval: 0.7, repeats: true) { [weak self] _ in self?.drain() }
        store.objectWillChange
            .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.writeState() }
            .store(in: &cancellables)
        writeState()
    }

    private func drain() {
        let files = (try? FileManager.default.contentsOfDirectory(at: Self.folder, includingPropertiesForKeys: nil)) ?? []
        for url in files.filter({ $0.pathExtension == "json" }).sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            defer { try? FileManager.default.removeItem(at: url) }
            guard let data = try? Data(contentsOf: url),
                  let cmd = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let action = cmd["action"] as? String else { continue }
            run(action, cmd)
        }
    }

    private func run(_ action: String, _ cmd: [String: Any]) {
        switch action {
        case "add_task":
            guard let title = cmd["title"] as? String else { return }
            let raw = cmd["due"] as? String
            let due = raw.flatMap(Self.parseISO)
            // «2026-12-05» alone is a day, not midnight: no alarm.
            let dateOnly = raw.map { !$0.contains("T") && !$0.contains(":") } ?? false
            store.addTask(title, due: due, dueHasTime: !dateOnly)
        case "complete_task":
            guard let title = cmd["title"] as? String else { return }
            if store.reminders.access == .granted {
                _ = store.reminders.complete(matching: title)
            } else if let t = store.tasks.first(where: { $0.title.lowercased().contains(title.lowercased()) && !$0.done }) {
                store.toggle(t)
            }
        case "add_note":
            guard let text = cmd["text"] as? String else { return }
            let first = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? text
            store.saveNote(title: String(first.prefix(48)), text: text)
        case "write_bloc":
            guard let text = cmd["text"] as? String else { return }
            store.note = store.note.isEmpty ? text : store.note + "\n" + text
        case "plan_day":
            store.planDay()
        case "wrap_up":
            store.wrapUp()
        case "start_focus":
            let minutes = min(180, max(1, (cmd["minutes"] as? Double) ?? 25))
            store.focus.length = minutes * 60
            store.focus.taskTitle = cmd["task"] as? String
            store.focus.reset()
            store.focus.start()
        case "stop_focus":
            store.focus.reset()
        case "keep_awake":
            let hours = min(24, (cmd["hours"] as? Double) ?? 2)   // at most a day
            if hours <= 0 { store.awake.turnOff() } else { store.awake.turnOn(for: hours * 3600) }
        default:
            break
        }
        writeState()
    }

    private func writeState() {
        let fmt = ISO8601DateFormatter()
        let open: [[String: Any]]
        let closed: [[String: Any]]
        if store.reminders.access == .granted {
            open = store.reminders.todo.map { ["titulo": $0.title, "hora": $0.due.map(fmt.string) ?? "", "lista": $0.list] }
            closed = store.reminders.done.map { ["titulo": $0.title] }
        } else {
            open = store.tasks.filter { !$0.done }.map { ["titulo": $0.title] }
            closed = store.tasks.filter(\.done).map { ["titulo": $0.title] }
        }
        let state: [String: Any] = [
            "actualizado": fmt.string(from: Date()),
            "recordatorios_conectados": store.reminders.access == .granted,
            "por_hacer": open,
            "hechas_hoy": closed,
            "foco": ["estado": store.focus.statusLabel, "queda": store.focus.label, "tarea": store.focus.taskTitle ?? ""],
            "despierto": store.awake.isOn,
            "bloc": store.note,
        ]
        if let data = try? JSONSerialization.data(withJSONObject: state, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: Self.stateFile, options: .atomic)
        }
    }

    static func parseISO(_ s: String) -> Date? {
        let full = ISO8601DateFormatter()
        if let d = full.date(from: s) { return d }
        let local = DateFormatter()
        local.locale = Locale(identifier: "en_US_POSIX")
        for f in ["yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd HH:mm", "yyyy-MM-dd"] {
            local.dateFormat = f
            if let d = local.date(from: s) { return d }
        }
        return nil
    }
}

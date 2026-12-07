import Foundation

/// A small plain-text log in Nido's folder (`nido.log`), for finding bugs. It can hold what you
/// dictate and the names of your tasks and events, so it is off unless you turn it on with
/// `defaults write app.nido.notch nido.debug -bool true` (and off again with `-bool false`).
/// It keeps itself small: past 1 MB the older half is dropped.
enum Diag {
    private static let stamp = ISO8601DateFormatter()
    private static let limit = 1_000_000

    static var isOn: Bool { UserDefaults.standard.bool(forKey: "nido.debug") }
    private static var file: URL { NidoStore.folder.appendingPathComponent("nido.log") }

    /// At launch: with the log off, a log left from before is deleted.
    static func clearIfOff() {
        if !isOn { try? FileManager.default.removeItem(at: file) }
    }

    static func log(_ message: String) {
        guard isOn else { return }
        let line = "\(stamp.string(from: Date())) \(message)\n"
        let url = file
        if let handle = try? FileHandle(forWritingTo: url) {
            let size = (try? handle.seekToEnd()) ?? 0
            handle.write(line.data(using: .utf8)!)
            try? handle.close()
            if size > limit, let data = try? Data(contentsOf: url) {
                try? data.suffix(limit / 2).write(to: url, options: .atomic)
            }
        } else {
            try? line.write(to: url, atomically: true, encoding: .utf8)
        }
    }
}

/// Demo mode, for recording videos: made-up tasks, events and notes instead of yours, and
/// nothing of yours is saved over while it is on. Turn on with
/// `defaults write app.nido.notch nido.demo -bool true` and restart Nido.
enum Demo {
    static var isOn: Bool { UserDefaults.standard.bool(forKey: "nido.demo") }

    static func today(_ hour: Int, _ minute: Int = 0) -> Date {
        Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
    }

    static let note = """
    10:12 · Paleta: lavanda, arena y verde salvia
    11:40 · Idea: que el pájaro salude al abrir
    16:05 · Probar todo en el móvil primero
    """
}

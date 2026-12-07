import Foundation

/// Saves notes into Apple Notes (folder «Nido»), so they reach the iPhone through iCloud.
/// Notes has no public API on the Mac, so this uses AppleScript; the first time,
/// macOS asks whether Nido may control Notes.
enum AppleNotes {
    static let folderName = "Nido"

    static func add(title: String, body: String, completion: ((Bool) -> Void)? = nil) {
        // Test runs (NIDO_DATA_DIR) never touch the real Notes app.
        if ProcessInfo.processInfo.environment["NIDO_DATA_DIR"] != nil { completion?(true); return }
        let html = "<div><b>\(escapeHTML(title))</b></div>" +
            body.split(separator: "\n", omittingEmptySubsequences: false)
                .map { "<div>\(escapeHTML(String($0)).isEmpty ? "<br>" : escapeHTML(String($0)))</div>" }
                .joined()
        // The text travels as arguments (argv), never inside the script, so nothing in a note
        // can ever be read as AppleScript.
        let script = """
        on run argv
            set folderName to item 1 of argv
            tell application "Notes"
                if not (exists folder folderName) then make new folder with properties {name:folderName}
                make new note at folder folderName with properties {name:(item 2 of argv), body:(item 3 of argv)}
            end tell
        end run
        """
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script, folderName, title, html]
        let errors = Pipe()
        process.standardError = errors
        process.terminationHandler = { p in
            if p.terminationStatus != 0 {
                let message = String(data: errors.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                NSLog("Nido: Notas de Apple no guardó la nota: %@", message)
            }
            DispatchQueue.main.async { completion?(p.terminationStatus == 0) }
        }
        do { try process.run() } catch { completion?(false) }
    }

    private static func escapeHTML(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }
}

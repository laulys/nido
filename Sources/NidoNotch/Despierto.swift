import AppKit
import CoreImage.CIFilterBuiltins
import Darwin

// Despierto inside Nido. Ported from Despierto (github.com/laulys/despierto, main.swift):
// keeps the Mac on with the lid closed (`pmset -a disablesleep 1`), for 15 min … or without limit,
// and puts it back to normal on its own. It uses the same one-time permission as the app
// (/etc/sudoers.d/despierto, only for `pmset -a disablesleep 0/1`), the same watchdog and the same
// «active» mark, so the two never fight and Despierto's own safety net (if installed) also covers Nido.

struct Battery: Equatable {
    var percent: Int
    var charging: Bool
}

/// A Claude Code chat connected to Remote Control (it can be opened on the phone).
struct ClaudeSession: Identifiable, Equatable {
    let id: String
    let name: String
    let busy: Bool
    let updatedAt: Double
    var url: String { "https://claude.ai/code/\(id)" }
}

final class DespiertoModel: ObservableObject {
    @Published private(set) var isAwake = false
    @Published private(set) var startDate: Date?
    @Published private(set) var endDate: Date?
    @Published private(set) var now = Date()
    @Published private(set) var battery: Battery?
    @Published private(set) var claudeCodeOpen = false
    @Published private(set) var phoneSessions: [ClaudeSession] = []
    @Published var selectedSessionID: String?
    @Published var errorMessage: String?
    @Published var notice: String?
    @Published private(set) var needsSetup = false

    /// The chat for the QR: the one chosen, else the one working, else the newest.
    var selectedSession: ClaudeSession? {
        phoneSessions.first { $0.id == selectedSessionID } ?? phoneSessions.first
    }

    static let lowBatteryLimit = 10
    private static let timerMarker = "despierto-timer"
    private static let activeMark = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Despierto/activo")

    private var ticks = 0
    private var timer: Timer?

    init() {
        if DesignPreview.isActive { now = DesignPreview.now; return }
        startDate = UserDefaults.standard.object(forKey: "despierto.startDate") as? Date
        endDate = UserDefaults.standard.object(forKey: "despierto.endDate") as? Date
        recoverWatchdog()
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
    }

    /// Seconds left of the coffee break (nil = no limit).
    var remaining: TimeInterval? { endDate.map { max(0, $0.timeIntervalSince(now)) } }

    /// From 1 (just started) to 0 (done).
    var progress: Double {
        guard let startDate, let endDate, endDate > startDate else { return 1 }
        return min(1, max(0, endDate.timeIntervalSince(now) / endDate.timeIntervalSince(startDate)))
    }

    var chosenMinutes: Int? {
        guard let startDate, let endDate else { return nil }
        return Int((endDate.timeIntervalSince(startDate) / 60).rounded())
    }

    /// «18:24» or «1:05:10».
    var countdown: String {
        guard let remaining else { return "" }
        let s = Int(remaining.rounded(.up))
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
                         : String(format: "%02d:%02d", s / 60, s % 60)
    }

    // MARK: Actions

    func start(minutes: Int?) {
        guard !DesignPreview.isActive else { return }
        errorMessage = nil
        if let battery = DespiertoSystem.battery(), Self.batteryTooLow(battery) {
            errorMessage = "Queda un \(battery.percent) % de batería. Enchufa el Mac para activarlo."
            return
        }
        notice = nil
        cancelTimer()
        let start = Date()
        let end = minutes.map { start.addingTimeInterval(Double($0) * 60) }
        if DespiertoSystem.sudoPmset(1) {
            startWatchdog(until: end)
        } else {
            guard runAsAdmin(Self.setupScript(value: 1), prompt: Self.setupPrompt) else { return }
            if DespiertoSystem.passwordless { startWatchdog(until: end) }
        }
        saveDates(start: minutes == nil ? nil : start, end: end)
        Diag.log("Despierto: activado \(minutes.map { "\($0) min" } ?? "sin límite")")
        refresh()
    }

    func stop() {
        guard !DesignPreview.isActive else { return }
        errorMessage = nil
        if !DespiertoSystem.sudoPmset(0) {
            guard runAsAdmin(Self.setupScript(value: 0), prompt: Self.setupPrompt) else { return }
        }
        cancelTimer()
        saveDates(start: nil, end: nil)
        Diag.log("Despierto: vuelta a lo normal")
        refresh()
    }

    func copyRemoteControlCommand() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString("/remote-control", forType: .string)
    }

    private static let setupPrompt = "Nido necesita tu contraseña una vez para mantener el Mac despierto con la tapa cerrada. Después no te la volverá a pedir."

    /// First time only: installs the narrow permission (checked with visudo) and makes the change.
    /// Keeping the Mac awake (1) only happens if the permission was installed, because without it
    /// the watchdog could not put things back; going back to normal (0) always happens.
    private static func setupScript(value: Int) -> String {
        var script = "exec 2>&1; R=1"
        let user = NSUserName()
        if user.range(of: #"^[A-Za-z0-9._-]+$"#, options: .regularExpression) != nil {
            let rule = "\(user) ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1"
            script += "; T=$(/usr/bin/mktemp /tmp/despierto.XXXXXX)"
                + " && printf '%s\\n' '# Despierto: activar o desactivar disablesleep sin contrasena' '\(rule)' > \"$T\""
                + " && /usr/sbin/visudo -cf \"$T\""
                + " && /usr/bin/install -m 0440 -o root -g wheel \"$T\" \(DespiertoSystem.sudoersFile)"
                + "; R=$?; /bin/rm -f \"$T\""
        }
        if value == 1 { script += "; [ $R -eq 0 ] || exit 1" }
        script += "; /usr/bin/pmset -a disablesleep \(value) || exit 1"
        return script
    }

    /// The watchdog: a small process that carries on with the lid closed or Nido quit. It goes back
    /// to normal when the break ends, when the battery drops to the limit without a charger, and when
    /// the Mac shuts down or restarts. USR1 cancels it without touching anything.
    static func watchdogScript(until end: Date?) -> String {
        let endEpoch = end.map { Int($0.timeIntervalSince1970) } ?? 0
        return """
        END=\(endEpoch); LIMIT=\(lowBatteryLimit)
        MARK="$HOME/Library/Application Support/Despierto/activo"
        normal() { /usr/bin/sudo -n /usr/bin/pmset -a disablesleep 0 && /bin/rm -f "$MARK"; }
        trap 'kill $! 2>/dev/null; exit 0' USR1
        trap 'kill $! 2>/dev/null; normal; exit 0' TERM HUP
        while :; do
          /usr/bin/pmset -g | /usr/bin/grep -q 'SleepDisabled[[:space:]]*1' || { /bin/rm -f "$MARK"; exit 0; }
          NOW=$(/bin/date +%s); WAIT=30
          if [ "$END" -gt 0 ]; then
            [ "$NOW" -ge "$END" ] && break
            [ $((END - NOW)) -lt $WAIT ] && WAIT=$((END - NOW))
          fi
          BATT=$(/usr/bin/pmset -g batt)
          case "$BATT" in
            *"AC Power"*) ;;
            *) PCT=$(echo "$BATT" | /usr/bin/grep -Eo '[0-9]+%' | /usr/bin/head -1 | /usr/bin/tr -d '%')
               [ -n "$PCT" ] && [ "$PCT" -le "$LIMIT" ] && break ;;
          esac
          /bin/sleep $WAIT & wait $!
        done
        normal
        """
    }

    private func startWatchdog(until end: Date?) {
        guard !DespiertoSystem.anyTimerRunning() else {
            errorMessage = "Otro temporizador de Despierto sigue en marcha. Vuelve a lo normal y actívalo otra vez."
            return
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", Self.watchdogScript(until: end), Self.timerMarker]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            UserDefaults.standard.set(Int(process.processIdentifier), forKey: "despierto.timerPID")
            try? FileManager.default.createDirectory(at: Self.activeMark.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? Data("\(process.processIdentifier)\n".utf8).write(to: Self.activeMark, options: .atomic)
        } catch {
            errorMessage = "No se pudo poner el temporizador: \(error.localizedDescription)"
        }
    }

    /// Any Despierto watchdog running (ours or the Despierto app's): never start a second one.
    private var watchdogAlive: Bool { DespiertoSystem.anyTimerRunning() }

    /// After a restart: if the Mac is still kept awake but the watchdog is gone, finish or resume it.
    private func recoverWatchdog() {
        guard DespiertoSystem.sleepDisabled(), DespiertoSystem.passwordless, !watchdogAlive else { return }
        if let endDate, endDate <= Date() {
            guard DespiertoSystem.sudoPmset(0) else { return }
            try? FileManager.default.removeItem(at: Self.activeMark)
            saveDates(start: nil, end: nil)
            notice = "Despierto terminó mientras Nido estaba cerrado: tu Mac ya duerme como siempre."
        } else if endDate != nil || FileManager.default.fileExists(atPath: Self.activeMark.path) {
            startWatchdog(until: endDate)
        }
    }

    static func batteryTooLow(_ b: Battery) -> Bool { !b.charging && b.percent <= lowBatteryLimit }

    private func returnToNormal(lowBattery b: Battery) {
        guard DespiertoSystem.sudoPmset(0) else { return }
        cancelTimer()
        isAwake = false
        notice = "A las \(Date().formatted(date: .omitted, time: .shortened)), con la batería al \(b.percent) %, volvió solo a lo normal para que el Mac pudiera dormirse."
    }

    private func cancelTimer() {
        UserDefaults.standard.removeObject(forKey: "despierto.timerPID")
        try? FileManager.default.removeItem(at: Self.activeMark)
        for pid in DespiertoSystem.timerPIDs() { kill(pid, SIGUSR1) }
        // Give them a moment to go, so a new one can start cleanly.
        for _ in 0..<10 where DespiertoSystem.anyTimerRunning() { usleep(50_000) }
        // Still there: stop it for good (the new break, or normal, is set right after this).
        for pid in DespiertoSystem.timerPIDs() { kill(pid, SIGKILL) }
    }

    // MARK: Reading the system

    func refresh() {
        guard !DesignPreview.isActive else { return }
        isAwake = DespiertoSystem.sleepDisabled()
        if isAwake, FileManager.default.fileExists(atPath: Self.activeMark.path), !watchdogAlive {
            recoverWatchdog()
            isAwake = DespiertoSystem.sleepDisabled()
        }
        battery = DespiertoSystem.battery()
        if isAwake, let battery, Self.batteryTooLow(battery) { returnToNormal(lowBattery: battery) }
        claudeCodeOpen = DespiertoSystem.claudeCodeRunning()
        let sessions = DespiertoSystem.claudeSessions()
        if phoneSessions != sessions { phoneSessions = sessions }
        needsSetup = !FileManager.default.fileExists(atPath: DespiertoSystem.sudoersFile)
        let timerLost = endDate.map { $0.timeIntervalSinceNow < -10 } ?? false
        if isAwake, timerLost, DespiertoSystem.sudoPmset(0) { cancelTimer(); isAwake = false }
        if !isAwake || timerLost { saveDates(start: nil, end: nil) }
    }

    private func tick() {
        now = Date()
        ticks += 1
        let ended = endDate.map { $0 <= now } ?? false
        if ticks % 5 == 0 || ended { refresh() }
    }

    private func saveDates(start: Date?, end: Date?) {
        startDate = start
        endDate = end
        UserDefaults.standard.set(start, forKey: "despierto.startDate")
        UserDefaults.standard.set(end, forKey: "despierto.endDate")
    }

    private func runAsAdmin(_ command: String, prompt: String) -> Bool {
        func escape(_ s: String) -> String {
            s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        }
        let source = "do shell script \"\(escape(command))\" with prompt \"\(escape(prompt))\" with administrator privileges"
        NSApp.activate(ignoringOtherApps: true)
        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
        if let error {
            if (error[NSAppleScript.errorNumber] as? Int) != -128 {
                errorMessage = error[NSAppleScript.errorMessage] as? String ?? "Algo salió mal."
            }
            return false
        }
        errorMessage = nil
        return true
    }
}

enum DespiertoSystem {
    static let sudoersFile = "/etc/sudoers.d/despierto"

    static var passwordless: Bool {
        FileManager.default.fileExists(atPath: sudoersFile)
            && status("/usr/bin/sudo", ["-n", "-l", "/usr/bin/pmset", "-a", "disablesleep", "1"]) == 0
    }

    static func sudoPmset(_ value: Int) -> Bool {
        guard FileManager.default.fileExists(atPath: sudoersFile) else { return false }
        return status("/usr/bin/sudo", ["-n", "/usr/bin/pmset", "-a", "disablesleep", "\(value)"]) == 0
    }

    /// PIDs of every running Despierto watchdog (the marker is the shell's $0).
    static func timerPIDs() -> [Int32] {
        run("/bin/ps", ["-axww", "-o", "pid=,args="]).split(separator: "\n").compactMap { line in
            guard line.hasSuffix("despierto-timer"), line.contains("/bin/sh -c") else { return nil }
            return Int32(line.trimmingCharacters(in: .whitespaces).split(separator: " ").first ?? "")
        }
    }

    static func anyTimerRunning() -> Bool { !timerPIDs().isEmpty }

    static func isTimer(pid: Int32) -> Bool {
        // -ww: the full command line; without it ps cuts the long script and the marker is lost.
        run("/bin/ps", ["-ww", "-p", "\(pid)", "-o", "args="]).contains("despierto-timer")
    }

    static func sleepDisabled() -> Bool {
        for line in run("/usr/bin/pmset", ["-g"]).split(separator: "\n") where line.contains("SleepDisabled") {
            return line.split(whereSeparator: \.isWhitespace).last == "1"
        }
        return false
    }

    static func battery() -> Battery? {
        let output = run("/usr/bin/pmset", ["-g", "batt"])
        guard let range = output.range(of: #"\d+(?=%)"#, options: .regularExpression),
              let percent = Int(output[range]) else { return nil }
        return Battery(percent: percent, charging: output.contains("AC Power"))
    }

    static func claudeCodeRunning() -> Bool {
        run("/bin/ps", ["-axo", "comm="]).split(separator: "\n")
            .contains { $0.split(separator: "/").last?.trimmingCharacters(in: .whitespaces) == "claude" }
    }

    /// Claude Code chats connected to Remote Control (~/.claude/sessions/<pid>.json with a bridgeSessionId).
    static func claudeSessions() -> [ClaudeSession] {
        let folder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/sessions")
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        var connected: [ClaudeSession] = []
        for file in files where file.pathExtension == "json" {
            guard let data = try? Data(contentsOf: file),
                  let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  let pid = (json["pid"] as? NSNumber)?.int32Value,
                  kill(pid, 0) == 0 || errno == EPERM,
                  let id = json["bridgeSessionId"] as? String, id.hasPrefix("session_") else { continue }
            connected.append(ClaudeSession(
                id: id,
                name: (json["name"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "Chat sin nombre",
                busy: json["status"] as? String == "busy",
                updatedAt: (json["updatedAt"] as? NSNumber)?.doubleValue ?? 0))
        }
        connected.sort { ($0.busy ? 1 : 0, $0.updatedAt) > ($1.busy ? 1 : 0, $1.updatedAt) }
        return connected
    }

    @discardableResult
    static func status(_ path: String, _ args: [String]) -> Int32 {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        p.standardInput = FileHandle.nullDevice
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return -1 }
        p.waitUntilExit()
        return p.terminationStatus
    }

    private static func run(_ path: String, _ args: [String]) -> String {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = Pipe()
        do { try p.run() } catch { return "" }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }
}

/// A QR code for a link, made once.
enum QRCode {
    private static var cache: [String: NSImage] = [:]
    static func image(for text: String) -> NSImage? {
        if let hit = cache[text] { return hit }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)) else { return nil }
        let rep = NSCIImageRep(ciImage: output)
        let image = NSImage(size: rep.size)
        image.addRepresentation(rep)
        cache[text] = image
        return image
    }
}

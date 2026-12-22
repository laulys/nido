import AppKit
import Combine
import Foundation

struct TaskItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var done = false
    var detail: String? = nil
    var important = false
}

struct ClipItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var path: String
    var added = Date()
    var folder: Folder = .referencias
    var title: String? = nil
    var url: URL { URL(fileURLWithPath: path) }
    var name: String { title ?? url.deletingPathExtension().lastPathComponent }

    init(path: String, folder: Folder = .referencias, title: String? = nil) {
        self.path = path
        self.folder = folder
        self.title = title
    }

    // Older saves had no folder or title.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        path = try c.decode(String.self, forKey: .path)
        added = try c.decodeIfPresent(Date.self, forKey: .added) ?? Date()
        folder = try c.decodeIfPresent(Folder.self, forKey: .folder) ?? .referencias
        title = try c.decodeIfPresent(String.self, forKey: .title)
    }
}

/// Everything the notch shows, saved as one JSON file in Application Support.
final class NidoStore: ObservableObject {
    static let shared = NidoStore()

    @Published var tasks: [TaskItem] = []
    @Published var note: String = ""
    @Published var clips: [ClipItem] = []

    let focus = FocusTimer()
    let awake = AwakeManager()
    let calendar = CalendarModel()
    let reminders = RemindersModel()
    /// Reminders and starting events, shown in the notch.
    lazy var alerts = AlertCenter(reminders: reminders, calendar: calendar)
    /// Which cards show in Espacio and in what order.
    let workspace = Workspace()
    /// AirDrops arriving in Descargas.
    let airdrop = AirDropWatcher()
    let voice = VoiceNotes()
    /// Despierto, inside Nido: the Mac stays on with the lid closed.
    lazy var despierto = DespiertoModel()
    /// «Lienzo»: the day's free board.
    lazy var canvas = CanvasModel()

    private var cancellables = Set<AnyCancellable>()

    private struct Saved: Codable {
        var tasks: [TaskItem]
        var note: String
        var clips: [ClipItem]
    }

    static var folder: URL {
        if DesignPreview.isActive { return DesignPreview.scratchDirectory }
        // Tests can point Nido at another folder.
        if let dir = ProcessInfo.processInfo.environment["NIDO_DATA_DIR"] {
            let url = URL(fileURLWithPath: dir, isDirectory: true)
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            return url
        }
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("Nido Notch", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Where files promised by a drop (a screenshot thumbnail, Mail, Photos) are written before
    /// they move to the Lienzo.
    static var incomingFolder: URL {
        let dir = folder.appendingPathComponent("Entrando", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static var clipsFolder: URL {
        let dir = folder.appendingPathComponent("Clips", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private var file: URL { Self.folder.appendingPathComponent("nido.json") }

    init() {
        if DesignPreview.isActive {
            note = DesignPreview.note
            return
        }
        load()
        flattenClipFolders()
        // Save a moment after any change.
        Publishers.CombineLatest3($tasks, $note, $clips)
            .dropFirst()
            .debounce(for: .milliseconds(400), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.save() }
            .store(in: &cancellables)
        // Keep views that read the sub-models in step with them.
        for publisher in [focus.objectWillChange, awake.objectWillChange, calendar.objectWillChange,
                          reminders.objectWillChange, voice.objectWillChange] {
            publisher.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &cancellables)
        }
        voice.onFinished = { [weak self] text in self?.handleSpoken(text) }
    }

    func load() {
        guard !DesignPreview.isActive else { return }
        if Demo.isOn {
            tasks = []
            note = Demo.note
            return
        }
        guard let data = try? Data(contentsOf: file) else {
            tasks = [
                TaskItem(title: "Probar Nido en el notch", detail: "Hoy", important: true),
                TaskItem(title: "Soltar una captura en el notch"),
            ]
            return
        }
        guard let saved = try? JSONDecoder().decode(Saved.self, from: data) else {
            // Unreadable: keep a copy aside before anything is saved over it.
            let aside = Self.folder.appendingPathComponent("nido.roto-\(Int(Date().timeIntervalSince1970)).json")
            try? data.write(to: aside)
            Diag.log("No pude leer nido.json; copia guardada como \(aside.lastPathComponent)")
            tasks = [
                TaskItem(title: "Probar Nido en el notch", detail: "Hoy", important: true),
                TaskItem(title: "Soltar una captura en el notch"),
            ]
            return
        }
        tasks = saved.tasks
        note = saved.note
        clips = saved.clips.filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    func save() {
        // Demo mode never writes over your own tasks, Bloc or clips.
        guard !DesignPreview.isActive, !Demo.isOn else { return }
        let saved = Saved(tasks: tasks, note: note, clips: clips)
        if let data = try? JSONEncoder().encode(saved) {
            try? data.write(to: file, options: .atomic)
        }
    }

    // MARK: Tasks

    /// With Reminders connected the task goes there (and to the iPhone); otherwise it stays in Nido.
    /// A time in the text («a las 5», «mañana a las 10») becomes the reminder's alarm.
    /// Several things at once («comprar pan; llamar a Marta a las 5») become several tasks.
    @discardableResult
    func addTask(_ text: String, due explicitDue: Date? = nil, dueHasTime: Bool = true) -> Int {
        let pieces = explicitDue == nil ? Self.splitBrainDump(text) : [text]
        for piece in pieces {
            let title = piece.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else { continue }
            let spanish = explicitDue == nil ? SpanishDate.parse(title) : nil
            let english = (explicitDue == nil && spanish == nil) ? Self.parseDate(in: title) : nil
            let due = explicitDue ?? spanish?.date ?? english?.date
            let hasTime = explicitDue != nil ? dueHasTime : (english != nil || (spanish?.hasTime ?? false))
            let clean = Self.capitalized(spanish?.title ?? english?.title ?? title)
            if reminders.access == .granted {
                reminders.add(clean, due: due, hasTime: hasTime)
            } else {
                tasks.insert(TaskItem(title: clean, detail: due.map { Self.timeLabel($0) }), at: 0)
            }
        }
        return pieces.count
    }

    /// «Vaciar la cabeza»: one line, «;», a full stop or «y luego» separates things.
    static func splitBrainDump(_ text: String) -> [String] {
        var t = text.replacingOccurrences(of: " y luego ", with: "\n")
            .replacingOccurrences(of: " y después ", with: "\n")
            .replacingOccurrences(of: " y despues ", with: "\n")
            .replacingOccurrences(of: ";", with: "\n")
            .replacingOccurrences(of: "• ", with: "\n")
        // Full stops end a thing, but not inside times like 17.30.
        t = t.replacingOccurrences(of: #"\.(\s+|$)"#, with: "\n", options: .regularExpression)
        return t.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: "-–*"))) }
            .filter { $0.count > 1 }
    }

    static func capitalized(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }

    static func timeLabel(_ d: Date) -> String {
        d.formatted(.dateTime.weekday(.abbreviated).hour().minute().locale(Locale(identifier: "es_ES")))
    }

    /// «Planear el día» using today's calendar as busy time.
    @discardableResult
    func planDay() -> Int {
        calendar.refresh()
        let busy = calendar.events.map { (start: $0.start, end: $0.end) }
        return reminders.planDay(busy: busy)
    }

    /// «Cerrar el día»: what is left goes to tomorrow.
    @discardableResult
    func wrapUp() -> Int {
        if reminders.access == .granted { return reminders.wrapUp() }
        return 0
    }

    /// Bloc: turns the last written line into a task (⌘↩) and marks it in the Bloc.
    func blocLineToTask() {
        var lines = note.components(separatedBy: "\n")
        guard let i = lines.lastIndex(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty && !$0.hasPrefix("✓ ") })
        else { return }
        let line = lines[i].trimmingCharacters(in: .whitespaces)
        addTask(line)
        lines[i] = "✓ " + line
        note = lines.joined(separator: "\n")
    }

    /// Finds a date or time in Spanish or English text and returns the text without it.
    static func parseDate(in text: String) -> (title: String, date: Date)? {
        var normalized = text
        // «a las 5» → «a las 17:00» when 5 has already passed today and no am/pm is given.
        if let range = normalized.range(of: #"a las (\d{1,2})(?![:\d])"#, options: .regularExpression) {
            let hourText = normalized[range].replacingOccurrences(of: "a las ", with: "")
            if var hour = Int(hourText) {
                if hour < 8 { hour += 12 }
                normalized.replaceSubrange(range, with: "a las \(hour):00")
            }
        }
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue),
              let match = detector.firstMatch(in: normalized, range: NSRange(normalized.startIndex..., in: normalized)),
              let date = match.date, let r = Range(match.range, in: normalized) else { return nil }
        var title = normalized
        title.removeSubrange(r)
        title = title.replacingOccurrences(of: "  ", with: " ").trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        return (title.isEmpty ? text : title, date)
    }

    /// What a voice note became, for the little note that flies across the panel.
    struct VoiceResult: Identifiable, Equatable {
        enum Kind { case event, task, note }
        let id = UUID()
        let kind: Kind
        let title: String
        let when: String?
    }

    @Published var voiceResult: VoiceResult? = nil {
        didSet {
            // A quiet line under the orb says where it went.
            guard let r = voiceResult else { return }
            let place = r.kind == .event ? "Calendario" : (r.kind == .task ? "Hoy" : "el Bloc")
            voice.lastMessage = "Apuntado en \(place)" + (r.when.map { " · \($0)" } ?? "")
            let id = r.id
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
                if self?.voiceResult?.id == id { self?.voice.lastMessage = nil; self?.voiceResult = nil }
            }
        }
    }

    /// A voice note waiting for «¿Lo apunto así?». Everything in it can be edited before saving.
    struct PendingVoice: Equatable {
        enum Kind: String, CaseIterable { case note = "Nota", task = "Tarea", event = "Evento" }
        var kind: Kind
        var title: String
        var text: String
        var date: Date
        var hasTime: Bool
        /// Said with a day or time: an event also gets the date; a task gets it as its due date.
        var dated = false
        /// Dictated from the Hoy card: also a task in Hoy, even when it goes to Calendar.
        var fromTasks = false
    }

    @Published var pendingVoice: PendingVoice? = nil

    /// A voice note. With a day or a time («reunión el miércoles a las 10») it is proposed for Calendar;
    /// anything else is proposed as a note. Nothing is saved until you confirm it.
    func handleSpoken(_ text: String) {
        let fromTasks = voice.source == .tasks
        Diag.log("Voz (\(fromTasks ? "Hoy" : "orb")): «\(text)»")
        if let parsed = SpanishDate.parse(text) {
            pendingVoice = PendingVoice(kind: .event, title: parsed.title, text: text,
                                        date: parsed.date, hasTime: parsed.hasTime, dated: true, fromTasks: fromTasks)
        } else {
            let firstLine = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? text
            pendingVoice = PendingVoice(kind: fromTasks ? .task : .note, title: Self.capitalized(String(firstLine.prefix(48))),
                                        text: text, date: Self.nextHour(), hasTime: true, fromTasks: fromTasks)
        }
    }

    static func nextHour() -> Date {
        let cal = Calendar.current
        let next = cal.date(byAdding: .hour, value: 1, to: Date())!
        return cal.date(bySettingHour: cal.component(.hour, from: next), minute: 0, second: 0, of: next)!
    }

    /// «Apuntar»: saves the (maybe edited) voice note and lets it fly to its place.
    func confirmPending(_ p: PendingVoice) {
        guard !DesignPreview.isActive else { return }
        pendingVoice = nil
        let title = p.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Self.capitalized(p.text) : p.title
        let when = Self.whenLabel(p.date, hasTime: p.hasTime)
        // Whatever it becomes, it is always written on the Bloc too.
        appendToBloc(p.kind == .note ? p.text : (p.kind == .event || p.dated ? "\(title) · \(when)" : title))
        switch p.kind {
        case .event:
            if p.fromTasks { addTask(title, due: p.date) } // dictated in Hoy: also a task there
            let save = { [weak self] in
                guard let self else { return }
                if self.calendar.add(title: title, start: p.date, hasTime: p.hasTime) {
                    self.voiceResult = VoiceResult(kind: .event, title: title, when: when)
                } else if !p.fromTasks {
                    // No calendar access: keep it as a dated task so it is not lost.
                    self.addTask(title, due: p.date)
                    self.voiceResult = VoiceResult(kind: .task, title: title, when: when)
                }
            }
            let testing = ProcessInfo.processInfo.environment["NIDO_DATA_DIR"] != nil // tests never ask for permissions
            if calendar.access == .unknown && !testing { calendar.requestAccess { _ in save() } } else { save() }
        case .task:
            addTask(title, due: p.dated ? p.date : nil)
            voiceResult = VoiceResult(kind: .task, title: title, when: p.dated ? when : nil)
        case .note:
            addText(p.text)
            AppleNotes.add(title: title, body: p.text)
            voiceResult = VoiceResult(kind: .note, title: title, when: nil)
        }
        Diag.log("Voz guardada: \(p.kind.rawValue) «\(title)»\(p.fromTasks ? " + Hoy" : "") + Bloc")
    }

    func discardPending() { pendingVoice = nil }

    /// Adds «HH:mm · texto» as a new line on the Bloc.
    func appendToBloc(_ text: String) {
        let time = Date().formatted(.dateTime.hour().minute().locale(Locale(identifier: "es_ES")))
        note = note.isEmpty ? "\(time) · \(text)" : note + "\n\(time) · \(text)"
    }

    /// A plain note: on the Bloc (in sight), filed in Clips, and in Apple Notes › Nido.
    func saveNote(title: String, text: String) {
        guard !DesignPreview.isActive else { return }
        appendToBloc(text)
        addText(text)
        AppleNotes.add(title: title, body: text)
    }

    static func whenLabel(_ date: Date, hasTime: Bool) -> String {
        let es = Locale(identifier: "es_ES")
        let day = date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(es))
        return hasTime ? "\(day) · \(date.formatted(.dateTime.hour().minute().locale(es)))" : day
    }

    func toggle(_ task: TaskItem) {
        guard let i = tasks.firstIndex(of: task) else { return }
        tasks[i].done.toggle()
    }

    func remove(_ task: TaskItem) {
        tasks.removeAll { $0.id == task.id }
    }

    // MARK: Clips

    /// The last thing the bird put away; the notch shows «Guardado en …» for it.
    @Published var lastSaved: ClipItem? = nil

    /// Copies dropped files into the nest (so they stay even if the original moves), then files them.
    func addClips(_ urls: [URL], into folder: Folder? = nil) {
        for url in urls {
            let target = uniqueURL(for: url.lastPathComponent)
            do {
                try FileManager.default.copyItem(at: url, to: target)
                file(target, folder: folder)
            } catch {
                NSLog("Nido: could not copy \(url.path): \(error)")
            }
        }
    }

    /// Dropped text becomes a note in the nest.
    func addText(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let firstLine = trimmed.split(whereSeparator: \.isNewline).first.map(String.init) ?? "Nota"
        let name = String(firstLine.prefix(40)).replacingOccurrences(of: "/", with: "-")
        let target = uniqueURL(for: "\(name).md")
        try? trimmed.write(to: target, atomically: true, encoding: .utf8)
        file(target)
    }

    /// Reads the file for a good name and keeps it on the Clips shelf (no sub-folders on the Mac).
    private func file(_ url: URL, folder forced: Folder? = nil, title forcedTitle: String? = nil) {
        Task { @MainActor in
            let result = await Organizer.organize(url)
            // Everything stays together in Nido's Clips folder: no sub-folders on the Mac.
            let clip = ClipItem(path: url.path, folder: forced ?? result.folder, title: forcedTitle ?? result.title)
            self.clips.insert(clip, at: 0)
            self.lastSaved = clip
        }
    }

    func addClipFile(_ url: URL) { file(url) }

    /// Earlier versions sorted clips into Trabajo / Personal / Referencias / Ideas sub-folders.
    /// Puts them back together in the Clips folder and removes the empty sub-folders.
    private func flattenClipFolders() {
        let root = Self.clipsFolder
        var changed = false
        for i in clips.indices {
            let url = clips[i].url
            guard url.deletingLastPathComponent().standardizedFileURL != root.standardizedFileURL,
                  url.path.hasPrefix(root.path), FileManager.default.fileExists(atPath: url.path) else { continue }
            let target = uniqueURL(for: url.lastPathComponent, in: root)
            if (try? FileManager.default.moveItem(at: url, to: target)) != nil {
                clips[i].path = target.path
                changed = true
            }
        }
        for folder in Folder.allCases {
            let dir = root.appendingPathComponent(folder.rawValue, isDirectory: true)
            if let items = try? FileManager.default.contentsOfDirectory(atPath: dir.path),
               items.filter({ !$0.hasPrefix(".") }).isEmpty {
                try? FileManager.default.removeItem(at: dir)
            }
        }
        if changed { Diag.log("Clips: sacados de las carpetas"); save() }
    }

    func removeClip(_ clip: ClipItem) {
        // To the Trash, not deleted: it can still be put back from there.
        try? FileManager.default.trashItem(at: clip.url, resultingItemURL: nil)
        clips.removeAll { $0.id == clip.id }
    }

    func uniqueURL(for name: String, in folder: URL? = nil) -> URL {
        let dir = folder ?? Self.clipsFolder
        var candidate = dir.appendingPathComponent(name)
        let base = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension
        var n = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = dir.appendingPathComponent(ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)")
            n += 1
        }
        return candidate
    }

    /// Interactive screenshot straight into the nest (macOS's own `screencapture -i`).
    func takeScreenshot() {
        guard !DesignPreview.isActive else { return }
        let formatter = DateFormatter()
        formatter.dateFormat = "HH.mm.ss"
        let url = uniqueURL(for: "Captura \(formatter.string(from: Date())).png")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = ["-i", url.path]
        process.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async {
                if FileManager.default.fileExists(atPath: url.path) { self?.addClipFile(url) }
            }
        }
        try? process.run()
    }
}

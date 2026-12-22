import AppKit
import Foundation
import SwiftUI
import ThinkingOrbsKit

/// A separate, noninteractive render process. No controller, inbox, live store or services
/// are started. Run the built executable directly with `--design-preview <output-folder>`.
/// Models check this flag before their first read, write, timer or system-service creation.
enum DesignPreview {
    static var isDemo: Bool {
        CommandLine.arguments.contains("--design-demo") || Bundle.main.bundleIdentifier == "app.nido.designreview"
    }
    static var isActive: Bool {
        isDemo || CommandLine.arguments.contains("--design-preview")
            || CommandLine.arguments.contains("--app-icon")
    }

    static let calendar: Calendar = {
        var value = Calendar(identifier: .gregorian)
        value.locale = Locale(identifier: "es_ES")
        value.timeZone = TimeZone(identifier: "Europe/Madrid")!
        value.firstWeekday = 2
        return value
    }()

    static var now: Date { isActive ? date(hour: 9, minute: 41) : Date() }

    static func date(hour: Int, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 10, day: 22, hour: hour, minute: minute))!
    }

    // A fail-safe path for accidental folder lookups; preview does not create it or persist models.
    static let scratchDirectory = FileManager.default.temporaryDirectory
        .appendingPathComponent("nido-design-preview-\(ProcessInfo.processInfo.processIdentifier)", isDirectory: true)

    static let note = """
    Capturar primero. Organizar después.

    Una idea para el proyecto:
    dejar espacio para lo importante.
    """

    static var events: [CalendarModel.Event] {
        [.init(id: "preview-review", title: "Revisión de diseño", start: date(hour: 11),
               end: date(hour: 11, minute: 30), calendarName: "Trabajo", isAllDay: false,
               meetingURL: nil, editable: true),
         .init(id: "preview-coffee", title: "Café con Marta", start: date(hour: 16),
               end: date(hour: 16, minute: 45), calendarName: "Personal", isAllDay: false,
               meetingURL: nil, editable: false)]
    }

    static var reminders: [RemindersModel.Item] {
        [.init(id: "preview-sketch", title: "Hacer boceto", due: date(hour: 12), hasTime: true,
               done: false, list: "Trabajo", priority: 1, listID: "preview-work"),
         .init(id: "preview-proposal", title: "Enviar propuesta", due: date(hour: 18), hasTime: true,
               done: false, list: "Trabajo", listID: "preview-work"),
         .init(id: "preview-read", title: "Leer referencias", due: nil, hasTime: false,
               done: false, list: "Ideas", listID: "preview-ideas")]
    }

    static var completedReminders: [RemindersModel.Item] {
        [.init(id: "preview-idea", title: "Revisar idea", due: nil, hasTime: false,
               done: true, list: "Ideas", listID: "preview-ideas")]
    }

    static var draft: NidoStore.PendingVoice {
        .init(kind: .event, title: "Reunión con el equipo",
              text: "Reunión con el equipo hoy a las once",
              date: date(hour: 11), hasTime: true, dated: true)
    }

    // Match the style/look checked for this editorial capture session. These are fixture
    // values, not reads from or writes to the live application's persistent preferences.
    static let voiceStyle = OrbStyle.aura
    static let look = NidoLook.glass

    /// Process-only preferences shared by the offscreen renderer and visible design window.
    /// The returned defaults are in memory; the argument domain is also volatile.
    static func prepareEnvironment() -> UserDefaults {
        let values: [String: Any] = ["nido.demo": false, "nido.debug": false,
            "nido.orb.style": voiceStyle.rawValue, "nido.orb.tint": "white", "nido.look": look.rawValue,
            "nido.cards.order": "hoy,voz,calendario,foco,bloc", "nido.cards.hidden": "",
            "nido.focus.sound": false, "nido.alerts": true,
            "AppleLocale": "es_ES", "AppleLanguages": ["es"], "AppleFirstWeekday": ["gregorian": 2]]
        UserDefaults.standard.setVolatileDomain(values, forName: UserDefaults.argumentDomain)
        NSTimeZone.default = calendar.timeZone
        return PreviewDefaults(values: values)
    }

    /// Only the command-line process is exited by AppDelegate. This never addresses another app.
    @MainActor static func runIfRequested() -> Int32? {
        if CommandLine.arguments.contains("--app-icon") {
            return AppIconExport.run()
        }
        guard CommandLine.arguments.contains("--design-preview") else { return nil }
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "--design-preview"), i + 1 < args.count,
              !args[i + 1].hasPrefix("--") else {
            fputs("Usage: NidoNotch --design-preview <output-folder>\n", stderr)
            return 64
        }
        let directory = URL(fileURLWithPath: args[i + 1], isDirectory: true).standardizedFileURL
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let defaults = prepareEnvironment()
            let store = NidoStore() // Intentionally not NidoStore.shared.
            let vm = NotchViewModel()
            vm.mode = .open
            vm.glassShown = look == .glass
            vm.calendarDay = now
            vm.notchSize = CGSize(width: 185, height: 32)

            var outputs: [[String: Any]] = []
            func capture<V: View>(_ name: String, _ view: V, width: CGFloat, height: CGFloat, scale: CGFloat = 1) throws {
                let content = view
                    .frame(width: width, height: height)
                    .environment(\.locale, Locale(identifier: "es_ES"))
                    .environment(\.calendar, calendar)
                    .environment(\.timeZone, calendar.timeZone)
                    .environment(\.colorScheme, .dark)
                    .defaultAppStorage(defaults)
                    .orbFrozenTime(2.4)
                    .transaction { $0.animation = nil; $0.disablesAnimations = true }
                    .allowsHitTesting(false)
                // ImageRenderer omits AppKit-backed fields, menus and scroll contents. An
                // unshown hosting window paints the actual controls without screen capture,
                // activation, a notch controller or any opportunity for interaction.
                let size = NSSize(width: width, height: height)
                let hosting = NSHostingView(rootView: content)
                hosting.frame = NSRect(origin: .zero, size: size)
                let window = NSWindow(contentRect: hosting.frame, styleMask: [.borderless], backing: .buffered, defer: false)
                window.isReleasedWhenClosed = false
                window.isOpaque = false
                window.backgroundColor = .clear
                window.ignoresMouseEvents = true
                window.contentView = hosting
                window.appearance = NSAppearance(named: .darkAqua)
                defer { window.contentView = nil; window.close() }
                hosting.layoutSubtreeIfNeeded()
                // Let SwiftUI complete its first AppKit layout. All reachable onAppear model
                // refreshes are fixture-only, and no service/controller was started.
                RunLoop.main.run(until: Date().addingTimeInterval(0.5))
                hosting.layoutSubtreeIfNeeded()
                hosting.displayIfNeeded()
                guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil,
                    pixelsWide: Int(width * scale), pixelsHigh: Int(height * scale),
                    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else {
                    throw PreviewError.render(name)
                }
                bitmap.size = size
                if let bytes = bitmap.bitmapData { memset(bytes, 0, bitmap.bytesPerRow * bitmap.pixelsHigh) }
                hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
                guard let png = bitmap.representation(using: NSBitmapImageRep.FileType.png, properties: [:]) else {
                    throw PreviewError.render(name)
                }
                try png.write(to: directory.appendingPathComponent(name), options: Data.WritingOptions.atomic)
                outputs.append(["file": name, "width": bitmap.pixelsWide, "height": bitmap.pixelsHigh,
                                "logicalWidth": width, "logicalHeight": height,
                                "scale": scale, "view": String(describing: V.self),
                                "data": "fictional fixtures only"])
                print("Rendered \(name) · \(bitmap.pixelsWide)×\(bitmap.pixelsHigh)")
            }

            try capture("notch-redesign.png", OpenView(vm: vm, store: store).background(Theme.ink), width: 1080, height: 384)
            try capture("notch-redesign@2x.png", OpenView(vm: vm, store: store).background(Theme.ink), width: 1080, height: 384, scale: 2)
            try capture("notch-root.png", NotchRootView(vm: vm, store: store), width: 1096, height: 384)
            try capture("notch-voice.png", VoiceCard(voice: store.voice), width: 230, height: 300)
            store.voice.configureDesignPreview(state: .listening, transcript: "Reunión con el equipo hoy a las once", level: 0.35)
            try capture("notch-voice-listening.png", VoiceCard(voice: store.voice), width: 230, height: 300)
            store.voice.configureDesignPreview(state: .idle)
            let reviewStore = NidoStore()
            reviewStore.pendingVoice = draft
            try capture("notch-review.png", OpenView(vm: vm, store: reviewStore).background(Theme.ink), width: 1080, height: 384)
            try capture("notch-confirm.png", ConfirmNote(draft: draft, save: { _ in }, discard: {}).background(Theme.ink), width: 420, height: 380)
            vm.page = .customize
            try capture("notch-customize.png", OpenView(vm: vm, store: store).background(Theme.ink), width: 1080, height: 384)
            vm.page = .space
            vm.focusEditing = true
            try capture("notch-focus-edit.png", OpenView(vm: vm, store: store).background(Theme.ink), width: 1080, height: 384)
            vm.goBack()
            vm.showCalendar = true
            try capture("notch-calendar.png", OpenView(vm: vm, store: store).background(Theme.ink), width: 1080, height: 384)
            vm.calendarEditID = "preview-review"
            try capture("notch-calendar-edit.png", OpenView(vm: vm, store: store).background(Theme.ink), width: 1080, height: 384)

            // A timer owned only by this render process. No store subscriptions, persistence
            // or completion sound; stop it even if either native capture fails.
            let previewFocus = FocusTimer()
            previewFocus.start()
            defer { previewFocus.stop() }
            try capture("notch-focus-running@2x.png", FocusMini(focus: previewFocus, editing: .constant(false)),
                        width: 210, height: 138, scale: 2)
            previewFocus.pause()
            try capture("notch-focus-paused@2x.png", FocusMini(focus: previewFocus, editing: .constant(false)),
                        width: 210, height: 138, scale: 2)
            previewFocus.stop()

            vm.goBack()
            vm.page = .space
            vm.mode = .closed
            vm.glassShown = false
            try capture("notch-closed@2x.png", NotchRootView(vm: vm, store: store),
                        width: vm.closedSize.width + 16, height: vm.notchSize.height, scale: 2)

            let manifest: [String: Any] = ["mode": "design-preview", "fixtureDate": "2026-10-22T09:41:00+02:00",
                "locale": "es_ES", "timeZone": "Europe/Madrid", "data": "fictional fixtures only",
                "liveServicesStarted": false, "userPreferencesWritten": false,
                "voiceStyle": voiceStyle.rawValue, "voiceStyleName": voiceStyle.name, "look": look.rawValue,
                "voiceInput": "fixture transcript and audio level; microphone and speech recognition not started",
                "focusStateSource": "ephemeral in-memory FocusTimer using start, pause and stop; no saved session",
                "animation": "Aura uses its native TimelineView phase; these are still frames, not a frozen or timing-validated animation",
                "limitations": ["Fictional example content, not user research or evidence of live service integration.",
                    "Offscreen glass does not reproduce the user's desktop backdrop; standalone OpenView captures use a solid ink background.",
                    "Aura frame phases can vary between images or runs; pixel-identical repeatability is not asserted.",
                    "Canvas capture reserved: its view installs global gesture monitors and was not mounted."],
                "renderer": "NSHostingView in an unshown noninteractive window", "outputs": outputs]
            let json = try JSONSerialization.data(withJSONObject: manifest, options: [.prettyPrinted, .sortedKeys])
            try json.write(to: directory.appendingPathComponent("design-preview.json"), options: .atomic)
            return 0
        } catch {
            fputs("Design preview failed: \(error)\n", stderr)
            return 1
        }
    }

    private enum PreviewError: Error { case render(String) }
}

/// A separate AppStorage dictionary for the noninteractive fixture views.
private final class PreviewDefaults: UserDefaults {
    private var values: [String: Any]
    init(values: [String: Any]) {
        self.values = values
        super.init(suiteName: "app.nido.design-preview.memory")!
    }
    override func object(forKey defaultName: String) -> Any? { values[defaultName] }
    override func set(_ value: Any?, forKey defaultName: String) { values[defaultName] = value }
    override func removeObject(forKey defaultName: String) { values.removeValue(forKey: defaultName) }
    override func register(defaults registrationDictionary: [String: Any]) {
        values.merge(registrationDictionary) { existing, _ in existing }
    }
}

/// A fixed noise tile in design renders; the live app keeps the system RNG.
struct PreviewRandomNumberGenerator: RandomNumberGenerator {
    private var system = SystemRandomNumberGenerator()
    private var state: UInt64 = 20261022
    mutating func next() -> UInt64 {
        guard DesignPreview.isActive else { return system.next() }
        // Mix all bits before UInt8 sampling; raw LCG low bits repeat every 256 pixels
        // and turn a 256px noise tile into visible vertical bands.
        state &+= 0x9E3779B97F4A7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58476D1CE4E5B9
        value = (value ^ (value >> 27)) &* 0x94D049BB133111EB
        return value ^ (value >> 31)
    }
}

import AppKit
import Combine
import SwiftUI

/// What the notch is doing right now.
final class NotchViewModel: ObservableObject {
    enum Mode { case closed, open, dropping, saved, alert, airdrop }

    @Published var mode: Mode = .closed
    /// A drop has been let go and is being read (a promised file can take a moment): the card
    /// stays until it lands.
    @Published var organizing = false
    @Published var showClips = false { didSet { if showClips { page = .space; showMirror = false; showCalendar = false; showDespierto = false } } }
    /// The camera mirror. Never left on: closing the notch turns it off.
    @Published var showMirror = false { didSet { if showMirror { page = .space; showClips = false; showCalendar = false; showDespierto = false } } }
    /// The big calendar: any month, any year, any day.
    @Published var showCalendar = false { didSet { if showCalendar { page = .space; showClips = false; showMirror = false; showDespierto = false } } }
    /// Despierto: keep the Mac on with the lid closed.
    @Published var showDespierto = false { didSet { if showDespierto { page = .space; showClips = false; showMirror = false; showCalendar = false } } }
    /// Espacio (the cards) or Personalizar (their settings).
    enum Page { case space, canvas, customize }
    @Published var page: Page = .space
    /// The day chosen in the big calendar.
    @Published var calendarDay = Date()
    /// An event of the big calendar is being added or changed: the panel stays open.
    @Published var editingEvent = false
    /// The glass ground is showing. It switches without animation: on at the start of opening,
    /// off only once the notch has finished closing, so blur and black never crossfade.
    @Published var glassShown = false
    /// Foco is showing its − / + editor.
    @Published var focusEditing = false

    /// Something opened from a card or the toolbar is showing instead of the bento.
    var inSubview: Bool { showCalendar || showClips || showMirror || showDespierto || focusEditing }
    /// «Volver»: back to the bento, the panel stays open.
    func goBack() {
        showCalendar = false; showClips = false; showMirror = false; showDespierto = false
        focusEditing = false; editingEvent = false; calendarEditID = nil
    }
    /// Opens the big calendar straight on this event's editor.
    var calendarEditID: String? = nil
    @Published var dropTargeted = false
    /// Where the bird looks, from -1 to 1 on each axis.
    @Published var look: CGSize = .zero
    /// How open the bird's beak is, 0…1: something is being dragged toward the notch.
    @Published var beak: CGFloat = 0
    /// The pointer has been still for a while: the closed bird dozes off.
    @Published var dozing = false

    var notchSize = CGSize(width: 185, height: 32)
    let openSize = CGSize(width: 1080, height: 384)
    /// Despierto on its own: a small card under the notch.
    let despiertoSize = CGSize(width: 440, height: 334)
    /// Bringing something to the nest: just the drop card under the notch, a little smaller than the panel.
    var dropSize: CGSize { CGSize(width: 860, height: notchSize.height + 262) }
    var panelSize: CGSize {
        if mode == .dropping { return dropSize }
        return showDespierto && mode == .open ? despiertoSize : openSize
    }
    let wing: CGFloat = 64

    /// The focus timer is running or paused: the closed notch shows only a small capsule with the time.
    @Published var timing = false
    let capsuleWidth: CGFloat = 92
    let capsuleGap: CGFloat = 6

    /// Despierto is on (mirrored so the root view redraws the capsules).
    @Published var awakeOn = false
    /// An AirDrop has arrived: the notch shows it in colour.
    @Published var airdropDone = false
    /// Receiving or received from AirDrop: a block under the notch.
    var airdropSize: CGSize { CGSize(width: max(notchSize.width + 250, 440), height: notchSize.height + 74) }

    /// The focus timer's capsule is showing beside the notch, which keeps its own size.
    var showsCapsules: Bool { timing }

    /// For hovering: covers the notch and both sides.
    var closedSize: CGSize {
        showsCapsules ? CGSize(width: notchSize.width + (capsuleGap + capsuleWidth) * 2, height: notchSize.height)
                      : CGSize(width: notchSize.width + wing * 2, height: notchSize.height)
    }
    /// «Guardado en …»: a little taller than the notch, with a row under it.
    var savedSize: CGSize { CGSize(width: notchSize.width + 280, height: notchSize.height + 52) }
    /// A reminder that has come due: title and two buttons under the notch.
    var alertSize: CGSize { CGSize(width: max(notchSize.width + 90, 280), height: notchSize.height + 80) }
    var isOpen: Bool { mode == .open || mode == .dropping }

    var close: () -> Void = {}
    var open: () -> Void = {}
    /// Something was dropped on the notch.
    var drop: ([DroppedThing]) -> Void = { _ in }
}

/// Borderless panel that floats above the menu bar, around the notch.
final class NotchPanel: NSPanel {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovable = false
        isFloatingPanel = true
        becomesKeyOnlyIfNeeded = true
        hidesOnDeactivate = false
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 3)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class NotchController {
    private let store: NidoStore
    private let vm = NotchViewModel()
    private var panel: NotchPanel!
    private var alertShownAt: Date?
    /// Despierto was turned on by «Durante el Foco» (so stopping the focus turns it off again).
    private var poller: Timer?
    private var sensor: DropSensorPanel?
    private var clickMonitor: Any?
    private var keyMonitor: Any?
    private var screen: NSScreen!
    private var notchRect: NSRect = .zero

    private var hoverStart: Date?
    private var leftAt: Date?
    private var dragChangeCount = 0
    private var dragging = false
    private var savedAt: Date?
    private var cancellables = Set<AnyCancellable>()

    init(store: NidoStore) {
        self.store = store
        vm.close = { [weak self] in self?.setMode(.closed) }
        vm.open = { [weak self] in self?.setMode(.open) }
        vm.drop = { [weak self] things in self?.takeDrop(things) }
        // A drag over the notch's area opens the card at once, even if the pointer got there
        // before the usual check saw it coming.
        vm.$dropTargeted.removeDuplicates().sink { [weak self] on in
            guard let self, on else { return }
            if self.vm.mode != .open && self.vm.mode != .dropping { self.setMode(.dropping) }
        }.store(in: &cancellables)
        // When the bird has filed something, say where.
        store.$lastSaved.compactMap { $0 }.receive(on: RunLoop.main).sink { [weak self] _ in
            guard let self else { return }
            self.vm.organizing = false
            // With the panel open, the card's own animation says where it went.
            if self.vm.mode != .open { self.setMode(.saved) }
            self.savedAt = Date()
        }.store(in: &cancellables)
        // A reminder that comes due opens the notch, even over other work.
        store.alerts.$current.receive(on: RunLoop.main).sink { [weak self] alert in
            guard let self else { return }
            if alert != nil {
                // Never over the open panel while you are working in it.
                if !self.vm.isOpen { self.setMode(.alert) }
                self.alertShownAt = Date()
            } else if self.vm.mode == .alert { self.setMode(.closed) }
        }.store(in: &cancellables)
        // «¿Lo apunto así?» needs the panel open and the keyboard, to edit and press ↩.
        store.$pendingVoice.receive(on: RunLoop.main).sink { [weak self] pending in
            guard let self, pending != nil else { return }
            if self.vm.mode != .open { self.setMode(.open) }
            self.vm.showClips = false
            self.vm.showMirror = false
            self.panel?.makeKey()
        }.store(in: &cancellables)
        store.airdrop.$state.receive(on: RunLoop.main).sink { [weak self] state in
            guard let self else { return }
            switch state {
            case .idle:
                self.vm.airdropDone = false
                if self.vm.mode == .airdrop { self.setMode(.closed) }
            case .receiving:
                self.vm.airdropDone = false
                if !self.vm.isOpen && self.vm.mode != .alert { self.setMode(.airdrop) }
            case .received:
                withAnimation(.easeOut(duration: 0.4)) { self.vm.airdropDone = true }
                if !self.vm.isOpen && self.vm.mode != .alert { self.setMode(.airdrop) }
            }
        }.store(in: &cancellables)
        store.awake.$isOn.combineLatest(store.despierto.$isAwake).receive(on: RunLoop.main).sink { [weak self] a, b in
            self?.vm.awakeOn = a || b
        }.store(in: &cancellables)
        // Timer running or paused: the closed notch switches to the capsule.
        store.focus.$state.receive(on: RunLoop.main).sink { [weak self] state in
            guard let self else { return }
            let timing = state == .running || state == .paused
            if self.vm.timing != timing {
                withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) { self.vm.timing = timing }
            }
        }.store(in: &cancellables)
        // While a voice note is recording, the panel takes the keyboard so Enter can stop it.
        store.voice.$state.receive(on: RunLoop.main).sink { [weak self] state in
            guard let self, state == .listening else { return }
            if self.vm.mode != .open { self.setMode(.open) }
            self.panel?.makeKey()
        }.store(in: &cancellables)
    }

    func show() {
        layout()
        let root = NotchRootView(vm: vm, store: store)
        let host = FirstClickHostingView(rootView: root)
        host.frame = panel.contentView?.bounds ?? .zero
        host.autoresizingMask = [.width, .height]
        panel.contentView = host
        panel.ignoresMouseEvents = true
        placeSensor()
        panel.orderFrontRegardless()

        dragChangeCount = NSPasteboard(name: .drag).changeCount
        poller = Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { [weak self] _ in self?.poll() }
        RunLoop.main.add(poller!, forMode: .common)

        // Enter or Return stops the recording and saves it; Esc throws it away.
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.store.voice.state == .listening else { return event }
            switch event.keyCode {
            case 36, 76: self.store.voice.stop(); return nil
            case 53: self.store.voice.cancel(); return nil
            default: return event
            }
        }

        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self, self.vm.isOpen, !self.dragging else { return }
            if !self.openRect.contains(NSEvent.mouseLocation) { self.setMode(.closed) }
        }

        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.layout() }

        // For testing: shows a sample alert, as a due reminder would.
        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("app.nido.debug.alert"), object: nil, queue: .main
        ) { [weak self] _ in
            self?.store.alerts.show(NotchAlert(id: "preview", title: "Llamar a Ana", time: Date(), source: .preview))
        }

        // For testing: opens the closed bird's beak (object «0…1») for five seconds.
        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("app.nido.debug.beak"), object: nil, queue: .main
        ) { [weak self] n in
            guard let self else { return }
            let v = CGFloat(Double(n.object as? String ?? "1") ?? 1)
            self.debugBeakUntil = Date().addingTimeInterval(5)
            self.vm.beak = v
        }

        // For testing: writes the reminders Hoy shows, with their dates and lists, to the log.
        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("app.nido.debug.reminders"), object: nil, queue: .main
        ) { [weak self] _ in self?.store.reminders.logShown() }

        // For testing: `notifyutil`-style ping writes what the panel shows right now to debug.png.
        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("app.nido.debug.snapshot"), object: nil, queue: .main
        ) { [weak self] _ in
            guard let view = self?.panel.contentView,
                  let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
            view.cacheDisplay(in: view.bounds, to: rep)
            let url = NidoStore.folder.appendingPathComponent("debug.png")
            try? rep.representation(using: .png, properties: [:])?.write(to: url)
            let fr = self?.panel.firstResponder.map { String(describing: type(of: $0)) } ?? "nada"
            Diag.log("Prueba: captura del panel (\(Int(view.bounds.width))×\(Int(view.bounds.height)), modo \(self?.vm.mode ?? .closed), teclado \(self?.panel.isKeyWindow == true ? "sí" : "no"), foco \(fr), app activa \(NSApp.isActive ? "sí" : "no"))")
        }
    }

    // MARK: Geometry

    private func pickScreen() -> NSScreen? {
        NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.main ?? NSScreen.screens.first
    }

    private func layout() {
        // No screen at all for a moment (lid closed with Despierto on): keep the last layout.
        guard let picked = pickScreen() else { return }
        screen = picked
        let f = screen.frame
        if let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea, screen.safeAreaInsets.top > 0 {
            notchRect = NSRect(x: f.minX + left.maxX, y: f.maxY - screen.safeAreaInsets.top,
                               width: right.minX - left.maxX, height: screen.safeAreaInsets.top)
        } else {
            // No notch: draw one of the usual size under the menu bar's top edge.
            let h = max(24, f.maxY - screen.visibleFrame.maxY)
            notchRect = NSRect(x: f.midX - 92.5, y: f.maxY - h, width: 185, height: h)
        }
        vm.notchSize = notchRect.size

        let margin: CGFloat = 60
        let size = NSSize(width: vm.openSize.width + margin * 2, height: vm.openSize.height + margin)
        let frame = NSRect(x: notchRect.midX - size.width / 2, y: f.maxY - size.height,
                           width: size.width, height: size.height)
        if panel == nil {
            panel = NotchPanel(contentRect: frame)
        } else {
            panel.setFrame(frame, display: true)
            // The sensor follows the notch when screens change.
            placeSensor()
        }
    }

    /// What the panel shows right now, on screen (nil when closed).
    private var shownRect: NSRect? {
        let size: CGSize
        switch vm.mode {
        case .closed: return nil
        case .open, .dropping: size = vm.panelSize
        case .saved: size = vm.savedSize
        case .alert: size = vm.alertSize
        case .airdrop: size = vm.airdropSize
        }
        let w = size.width + 16
        return NSRect(x: notchRect.midX - w / 2, y: screen.frame.maxY - size.height, width: w, height: size.height)
    }

    /// A small window exactly over the black notch and its wings, under the panel. While Nido is
    /// closed the panel lets the mouse through, and a drag from the Dock gives no other sign, so
    /// this is what feels a photo brought onto the notch: it opens the card, or takes the drop.
    private func placeSensor() {
        let w = notchRect.width + vm.wing * 2
        let r = NSRect(x: notchRect.midX - w / 2, y: notchRect.minY, width: w, height: notchRect.height)
        if sensor == nil {
            sensor = DropSensorPanel(
                onArrive: { [weak self] in
                    guard let self else { return }
                    self.dragging = true
                    if self.vm.mode != .open && self.vm.mode != .dropping { self.setMode(.dropping) }
                },
                onBegin: { [weak self] in self?.vm.organizing = true },
                onDrop: { [weak self] things in self?.takeDrop(things) })
        }
        sensor?.setFrame(r, display: false)
        sensor?.orderFrontRegardless()
        if let panel { sensor?.order(.below, relativeTo: panel.windowNumber) }
    }

    /// Everything dragged to Nido stays on the day's canvas; then Nido opens there to show it.
    private func takeDrop(_ things: [DroppedThing]) {
        Diag.log("Soltado en el notch: \(things.count) cosa(s), al lienzo")
        // The drag is over: from here the panel closes as soon as the pointer leaves it.
        dragging = false
        vm.dropTargeted = false
        vm.organizing = false
        let canvas = store.canvas
        canvas.goToday()
        for thing in things {
            switch thing {
            case .files(let urls):
                // Files written just for this drop (screenshot thumbnail, Mail…) land in «Entrando»
                // and move on; everything else (a clip from the shelf too) is copied.
                let inNest = urls.filter { $0.path.hasPrefix(NidoStore.incomingFolder.path) }
                let outside = urls.filter { !$0.path.hasPrefix(NidoStore.incomingFolder.path) }
                if !outside.isEmpty { canvas.add(urls: outside) }
                if !inNest.isEmpty { canvas.add(urls: inNest, move: true) }
            case .link(let url): canvas.addLink(url)
            case .image(let data): canvas.addImage(data: data)
            case .text(let text): canvas.addText(text)
            }
        }
        vm.goBack()
        vm.page = .canvas
        setMode(.open)
    }

    /// Where hovering wakes the notch: the notch, its wings and a little below.
    private var closedHotRect: NSRect {
        let w = vm.closedSize.width + 16
        return NSRect(x: notchRect.midX - w / 2, y: notchRect.minY - 6, width: w, height: notchRect.height + 6)
    }

    private var openRect: NSRect {
        let s = vm.panelSize
        return NSRect(x: notchRect.midX - s.width / 2, y: screen.frame.maxY - s.height, width: s.width, height: s.height)
    }

    private var alertRect: NSRect {
        let s = vm.alertSize
        return NSRect(x: notchRect.midX - s.width / 2, y: screen.frame.maxY - s.height, width: s.width, height: s.height)
    }

    private var savedRect: NSRect {
        let s = vm.savedSize
        return NSRect(x: notchRect.midX - s.width / 2, y: screen.frame.maxY - s.height, width: s.width, height: s.height)
    }

    /// Bringing something with the mouse: the nest opens well before it reaches the notch
    /// (a third of the way down a laptop screen, and wide on both sides).
    private var approachRect: NSRect { closedHotRect.insetBy(dx: -320, dy: -260) }

    // MARK: Behaviour

    private func setMode(_ requested: NotchViewModel.Mode) {
        var mode = requested
        // A reminder that came due while the panel was busy is shown when it closes, never lost
        // (and never left blocking the ones that come after it).
        if mode == .closed, store.alerts.current != nil, vm.mode != .alert { mode = .alert; alertShownAt = Date() }
        guard vm.mode != mode else { return }
        if mode == .dropping { Diag.log("Abriendo para soltar") }
        // Closed, the panel lets every click through; otherwise the poll lets it take the mouse
        // only over what it shows (see `shownRect`).
        if mode == .closed { panel.ignoresMouseEvents = true; vm.organizing = false }
        // Opening may spring a little; closing glides in without any bounce.
        let animation: Animation = mode == .closed
            ? .spring(response: 0.34, dampingFraction: 1)
            : .spring(response: 0.42, dampingFraction: 0.82)
        // Everything that opens is glass (with the Cristal look).
        if mode != .closed { vm.glassShown = true }
        // Opening shows the latest reminders (edited on the iPhone, say).
        if mode == .open { store.reminders.syncNow() }
        withAnimation(animation) { vm.mode = mode }
        if mode == .closed {
            panel.resignKey()
            NidoFocus.giveBack()
            vm.dropTargeted = false
            vm.editingEvent = false
            // The camera goes off at once; everything else is put back once the notch has closed,
            // so nothing inside swaps while it is shrinking.
            vm.showMirror = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                guard let self, self.vm.mode == .closed else { return }
                var t = Transaction(); t.disablesAnimations = true
                withTransaction(t) {
                    self.vm.glassShown = false
                            self.vm.showCalendar = false
                    self.vm.showDespierto = false
                    self.vm.calendarEditID = nil
                    self.vm.focusEditing = false
                    self.vm.page = .space
                }
            }
        }
    }

    private func poll() {
        let mouse = NSEvent.mouseLocation
        // The button as the app sees it, or as the mouse itself reports it. Neither can be
        // trusted for a drag from the Dock (a Downloads stack): both read «up» while the photo
        // is still held. So a drag is known by the drag pasteboard changing (every drag, from any
        // app, writes it when it starts), and it lasts while the button reads down or while it is
        // over Nido's own window.
        let appDown = NSEvent.pressedMouseButtons & 1 != 0
        let hidDown = CGEventSource.buttonState(.hidSystemState, button: .left)
        let pressed = appDown || hidDown
        let dragBoard = NSPasteboard(name: .drag)
        if dragBoard.changeCount != dragChangeCount {
            dragChangeCount = dragBoard.changeCount
            if !dragging {
                dragging = true
                Diag.log("Arrastrando algo (modo \(vm.mode))")
            }
        }
        // (A drag from the Dock reads «up» all along; the notch sensor and the card catch it.)
        let down = !dragging ? pressed : (pressed || vm.dropTargeted)

        if !down {
            if dragging { Diag.log("Fin del arrastre en modo \(vm.mode)") }
            if dragging && vm.mode == .dropping {
                // Give a drop on the panel a moment to land, then close if nothing came.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                    guard let self, self.vm.mode == .dropping, !self.vm.organizing, !self.vm.dropTargeted else { return }
                    self.setMode(.closed)
                }
            }
            dragging = false
        }
        // The panel window is much bigger than what it shows (an alert is 280 pt wide in a
        // 1200 pt window): it takes the mouse only over what is showing, so the rest never
        // swallows clicks meant for the apps below.
        // While the drop card is up (or a drop is landing) it always takes it: a drag from the
        // Dock does not report where the pointer is, so the pointer check would let the photo fall through.
        // On the Lienzo and the Espejo, Nido becomes the active app so the trackpad pinch reaches it.
        if vm.mode == .open, (vm.page == .canvas && !vm.inSubview) || vm.showMirror, shownRect?.contains(mouse) == true { NidoFocus.take() }
        let takesMouse = vm.mode == .dropping || vm.dropTargeted || vm.organizing
            || (shownRect?.insetBy(dx: -4, dy: -4).contains(mouse) ?? false)
        if panel.ignoresMouseEvents == takesMouse { panel.ignoresMouseEvents = !takesMouse }

        updateLook(mouse)

        switch vm.mode {
        case .alert:
            // «5 min» or «Hecho»; untouched, it goes after ten seconds (the pointer on it keeps it).
            if dragging && approachRect.contains(mouse) { setMode(.dropping); break }
            if alertRect.insetBy(dx: -16, dy: -16).contains(mouse) {
                alertShownAt = Date()
            } else if let alertShownAt, Date().timeIntervalSince(alertShownAt) > 10 {
                store.alerts.dismiss()
            }
        case .airdrop:
            // Goes by itself (the watcher clears it a few seconds after «recibido»).
            if dragging && approachRect.contains(mouse) { setMode(.dropping) }
        case .saved:
            // Stays while the pointer is on it, otherwise goes after a few seconds.
            if dragging && approachRect.contains(mouse) { setMode(.dropping); break }
            if savedRect.insetBy(dx: -16, dy: -16).contains(mouse) {
                savedAt = Date()
            } else if let savedAt, Date().timeIntervalSince(savedAt) > 3.5 {
                setMode(.closed)
            }
        case .closed:
            let openOnDrag = UserDefaults.standard.object(forKey: "nido.openOnDrag") as? Bool ?? true
            if dragging && openOnDrag && approachRect.contains(mouse) {
                setMode(.dropping)
            } else if !down && closedHotRect.contains(mouse) {
                if hoverStart == nil { hoverStart = Date() }
                if Date().timeIntervalSince(hoverStart!) > 0.12 {
                    setMode(.open)
                }
            } else {
                hoverStart = nil
            }
        case .open, .dropping:
            hoverStart = nil
            let inside = openRect.insetBy(dx: -24, dy: -24).contains(mouse)
            // Always shrinks back when the pointer leaves, whatever is showing; only a voice note
            // being recorded or waiting for «¿Lo apunto así?» keeps it open. While you are typing
            // it waits a little longer, so a slip of the mouse does not lose the field.
            let busy = store.voice.state == .listening || store.voice.state == .saving || store.pendingVoice != nil
                || vm.editingEvent
            if inside || dragging || busy {
                leftAt = nil
            } else {
                if leftAt == nil { leftAt = Date() }
                let delay = isTyping ? 2.5 : 0.45
                if Date().timeIntervalSince(leftAt!) > delay { setMode(.closed); leftAt = nil }
            }
        }
    }

    /// A text field or the Bloc has the cursor.
    private var isTyping: Bool {
        panel.isKeyWindow && panel.firstResponder is NSTextView
    }

    private var lastMouse = NSPoint.zero
    private var lastMoveAt = Date()
    /// For testing: holds a beak value set by the debug notification for a few seconds.
    private var debugBeakUntil: Date?

    private func updateLook(_ mouse: NSPoint) {
        // Dozes after two minutes of a still pointer; any movement wakes it.
        if mouse != lastMouse { lastMouse = mouse; lastMoveAt = Date() }
        let dozing = Date().timeIntervalSince(lastMoveAt) > 120
        if dozing != vm.dozing { vm.dozing = dozing }

        // The beak opens as a dragged thing comes closer (fully open within ~120 pt).
        if debugBeakUntil.map({ Date() < $0 }) != true {
            var beak: CGFloat = 0
            if dragging {
                let d = hypot(mouse.x - notchRect.midX, mouse.y - notchRect.midY)
                beak = max(0, min(1, 1 - (d - 120) / 600))
            }
            if abs(beak - vm.beak) > 0.04 || (beak == 0 && vm.beak != 0) { vm.beak = beak }
        }

        // Closed: the bird in the right wing. Open: the bird icon at the top left of the panel.
        let birdCenter = vm.isOpen
            ? NSPoint(x: notchRect.midX - vm.panelSize.width / 2 + 20 + 22, y: screen.frame.maxY - 36)
            : NSPoint(x: notchRect.maxX + vm.wing / 2, y: notchRect.midY)
        let dx = (mouse.x - birdCenter.x) / 400
        let dy = (birdCenter.y - mouse.y) / 300
        let look = CGSize(width: max(-1, min(1, dx)), height: max(-1, min(1, dy)))
        if abs(look.width - vm.look.width) > 0.04 || abs(look.height - vm.look.height) > 0.04 {
            vm.look = look
        }
    }
}

/// Nido's content view. It takes the first click even while Nido is not the active app (it
/// never is: the notch panel does not take focus from the app you are in), so a photo on the
/// canvas is chosen with one click, not two.
final class FirstClickHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Trackpad pinches (and other gestures) only go to the active app, and Nido is normally never
/// active, so it does not take your focus. While the pointer is on the Lienzo it becomes active,
/// so you can pinch to zoom; when the notch closes it hands the app you were in back to you.
enum NidoFocus {
    private static var previous: NSRunningApplication?

    static func take() {
        // Frontmost for the system, not only «active» for AppKit (a click on the non-activating
        // panel can make Nido active without bringing it to the front).
        let me = ProcessInfo.processInfo.processIdentifier
        let front = NSWorkspace.shared.frontmostApplication
        guard front?.processIdentifier != me else { return }
        if previous == nil { previous = front }
        NSApp.activate(ignoringOtherApps: true)
        NSApp.windows.first { $0 is NotchPanel }?.makeKey()
        Diag.log("Lienzo: Nido activa para los gestos del trackpad")
    }

    static func giveBack() {
        guard let app = previous else { return }
        previous = nil
        if !app.isTerminated { app.activate() }
    }
}

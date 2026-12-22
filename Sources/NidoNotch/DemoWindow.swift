import AppKit
import SwiftUI
import ThinkingOrbsKit

/// A visible, fixture-only review window. It deliberately does not instantiate NotchController:
/// no hover sensor, global event monitor, inbox, camera, microphone, AirDrop or service timers.
@MainActor
final class DesignDemoWindowController: NSObject, NSWindowDelegate {
    private let window: DesignDemoPanel
    private let store: NidoStore
    private let vm: NotchViewModel
    private let defaults: UserDefaults

    override init() {
        precondition(DesignPreview.isDemo)
        defaults = DesignPreview.prepareEnvironment()
        store = NidoStore()
        vm = NotchViewModel()
        vm.mode = .open
        vm.calendarDay = DesignPreview.now
        window = DesignDemoPanel(contentRect: NSRect(x: 0, y: 0, width: 1080, height: 428),
                                 styleMask: [.titled, .closable, .nonactivatingPanel],
                                 backing: .buffered, defer: false)
        super.init()
        window.title = "Nido — Vista de diseño"
        window.delegate = self
        window.isReleasedWhenClosed = false
        window.hidesOnDeactivate = false
        window.isFloatingPanel = true
        window.level = .floating
        window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        window.backgroundColor = NSColor(red: 44 / 255, green: 48 / 255, blue: 43 / 255, alpha: 1)
        window.appearance = NSAppearance(named: .darkAqua)
        vm.close = { [weak window] in window?.close() }

        let content = DesignDemoContent(vm: vm, store: store, close: { [weak window] in window?.close() })
            .environment(\.locale, Locale(identifier: "es_ES"))
            .environment(\.calendar, DesignPreview.calendar)
            .environment(\.timeZone, DesignPreview.calendar.timeZone)
            .environment(\.colorScheme, .dark)
            .defaultAppStorage(defaults)
            .orbFrozenTime(2.4)
        window.contentView = NSHostingView(rootView: content)
        window.setContentSize(NSSize(width: 1080, height: 428))
    }

    func show() {
        if let screen = NSScreen.main ?? NSScreen.screens.first {
            let visible = screen.visibleFrame
            window.setFrameOrigin(NSPoint(x: visible.midX - window.frame.width / 2,
                                          y: visible.maxY - window.frame.height - 8))
        }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) {
        // This is the separate --design-demo process. AppDelegate skips live-store cleanup.
        NSApp.terminate(nil)
    }
}

private final class DesignDemoPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    override func cancelOperation(_ sender: Any?) { close() }
    override func sendEvent(_ event: NSEvent) {
        // The review selectors use the pointer. Product fields must not receive tab focus,
        // typing or shortcuts even though their normal visual appearance is preserved.
        if event.type == .keyDown {
            if event.keyCode == 53 { close() }
            return
        }
        super.sendEvent(event)
    }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { close() } else { super.keyDown(with: event) }
    }
}

/// The real product stays at 1080×384 and is not disabled (which would recolour controls).
/// Only these review selectors handle input; the product receives neither clicks nor keyboard.
private struct DesignDemoContent: View {
    @ObservedObject var vm: NotchViewModel
    @ObservedObject var store: NidoStore
    let close: () -> Void
    @State private var selected: ReviewState = .nido

    private enum ReviewState: String, CaseIterable, Identifiable {
        case nido = "Tu nido", voice = "Revisar voz", focus = "Foco"
        case calendar = "Calendario", customize = "Personalizar"
        var id: String { rawValue }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Text("VISTA DE DISEÑO")
                    .font(.system(size: 10, weight: .semibold)).tracking(1)
                    .foregroundStyle(Theme.textInverse.opacity(0.7))
                    .padding(.trailing, 10)
                ForEach(ReviewState.allCases) { state in
                    Button { select(state) } label: {
                        Text(state.rawValue).font(.system(size: 12, weight: .medium))
                            .foregroundStyle(selected == state ? Theme.ink : Theme.textInverse)
                            .padding(.horizontal, 12).frame(height: 27)
                            .background(Capsule().fill(selected == state ? Theme.pearl : Color.clear))
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
                Text("Datos de ejemplo · Esc para cerrar")
                    .font(.system(size: 11)).foregroundStyle(Theme.textInverse.opacity(0.7))
                Button(action: close) { Image(systemName: "xmark").frame(width: 24, height: 24) }
                    .buttonStyle(.plain).foregroundStyle(Theme.textInverse)
                    .accessibilityLabel("Cerrar vista de diseño")
            }
            .padding(.horizontal, 20)
            .frame(width: 1080, height: 44)
            .background(Theme.ink)
            OpenView(vm: vm, store: store)
                .frame(width: 1080, height: 384)
                .background(Theme.ink)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .transaction { $0.animation = nil; $0.disablesAnimations = true }
        }
        .frame(width: 1080, height: 428)
        .onExitCommand(perform: close)
    }

    private func select(_ state: ReviewState) {
        vm.goBack()
        vm.page = .space
        store.pendingVoice = nil
        switch state {
        case .nido: break
        case .voice: store.pendingVoice = DesignPreview.draft
        case .focus: vm.focusEditing = true
        case .calendar: vm.calendarDay = DesignPreview.now; vm.showCalendar = true
        case .customize: vm.page = .customize
        }
        selected = state
    }
}

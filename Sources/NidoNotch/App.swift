import AppKit
import SwiftUI

@main
struct NidoNotchApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        // The app lives in the notch; it has no regular windows.
        Settings { EmptyView() }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var controller: NotchController?
    private var inbox: Inbox?
    private var designDemo: DesignDemoWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        Theme.registerFonts()
        if DesignPreview.isDemo {
            MainActor.assumeIsolated {
                let demo = DesignDemoWindowController()
                designDemo = demo
                demo.show()
            }
            return
        }
        // A separate render process exits before logs, services, windows or the shared store.
        if let status = MainActor.assumeIsolated({ DesignPreview.runIfRequested() }) { exit(status) }
        if MainActor.assumeIsolated({ Snapshot.runIfRequested() }) { exit(64) }
        Diag.clearIfOff()
        // `NidoNotch --drop-test`: checks what a drop of each kind is read as.
        if CommandLine.arguments.contains("--drop-test") {
            let pb = NSPasteboard(name: NSPasteboard.Name("nido-drop-test"))
            let tmp = FileManager.default.temporaryDirectory
            let file = tmp.appendingPathComponent("nido-prueba.txt")
            try? "hola".write(to: file, atomically: true, encoding: .utf8)
            let cases: [(String, () -> Void)] = [
                ("archivo", { pb.clearContents(); pb.writeObjects([file as NSURL]) }),
                ("enlace", { pb.clearContents(); pb.writeObjects([URL(string: "https://example.com/a")! as NSURL]) }),
                ("texto", { pb.clearContents(); pb.setString("Idea suelta", forType: .string) }),
                ("imagen", { pb.clearContents(); pb.setData(NSImage(size: NSSize(width: 4, height: 4)).tiffRepresentation ?? Data([0]), forType: .tiff) }),
            ]
            for (name, write) in cases {
                write()
                DropReader.read(pb, promisesInto: tmp) { things in
                    let kinds = things.map { t -> String in
                        switch t { case .files(let u): return "archivos(\(u.count))"; case .link: return "enlace"; case .image: return "imagen"; case .text: return "texto" }
                    }
                    print("\(name) → \(kinds)")
                }
            }
            pb.releaseGlobally()
            exit(0)
        }
        // `NidoNotch --speak "texto"` saves it as if it had been said (for testing; use NIDO_DATA_DIR).
        if let i = CommandLine.arguments.firstIndex(of: "--speak"), i + 1 < CommandLine.arguments.count {
            let store = NidoStore.shared
            if CommandLine.arguments.contains("--from-hoy") { store.voice.source = .tasks }
            store.handleSpoken(CommandLine.arguments[i + 1])
            if let p = store.pendingVoice {
                print("propuesta: \(p.kind.rawValue) «\(p.title)» \(p.kind == .event ? NidoStore.whenLabel(p.date, hasTime: p.hasTime) : "")")
                if CommandLine.arguments.contains("--confirm") { store.confirmPending(p) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                store.save()
                print("tareas:", store.tasks.map(\.title))
                print("clips:", store.clips.map { "\($0.folder.rawValue)/\($0.name)" })
                print("bloc:", store.note)
                print("resultado:", store.voiceResult.map { "\($0.kind) «\($0.title)» \($0.when ?? "")" } ?? "nada")
                exit(0)
            }
            return
        }
        // `NidoNotch --organize file…` prints where each file would go, without moving anything.
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--organize") {
            let files = args[(i + 1)...].map { URL(fileURLWithPath: $0) }
            Task {
                for url in files {
                    let r = await Organizer.organize(url)
                    print("\(url.lastPathComponent) → \(r.folder.rawValue) · «\(r.title)»")
                }
                exit(0)
            }
            return
        }
        controller = NotchController(store: NidoStore.shared)
        controller?.show()
        if CommandLine.arguments.contains("--show") { controller?.present() }
        inbox = Inbox(store: NidoStore.shared)
        NidoStore.shared.airdrop.start()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        controller?.present()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        guard !DesignPreview.isActive, !CommandLine.arguments.contains("--snapshot") else { return }
        NidoStore.shared.awake.turnOff()
        NidoStore.shared.save()
        NidoStore.shared.canvas.saveNow()
    }
}

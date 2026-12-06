import AppKit
import SwiftUI
import ThinkingOrbsKit

/// `NidoNotch --snapshot <folder>` renders each notch state to PNG and quits.
/// Used to check the layout without screen-recording permission.
@MainActor
enum Snapshot {
    static func runIfRequested() -> Bool {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "--snapshot"), i + 1 < args.count else { return false }
        let dir = URL(fileURLWithPath: args[i + 1], isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let store = NidoStore.shared
        let states: [(String, NotchViewModel.Mode, Bool, Bool)] = [
            ("1-cerrado-dormido", .closed, false, false),
            ("2-cerrado-despierto", .closed, true, true),
            ("3-abierto", .open, true, false),
            ("4-soltando", .dropping, false, false),
            ("5-espejo", .open, false, false),
            ("6-guardado", .saved, false, false),
            ("7-recordatorio", .alert, false, false),
            ("11-lienzo", .open, false, false),
            ("12-despierto", .open, true, false),
            ("13-foco-editar", .open, false, false),
            ("14-calendario", .open, false, false),
        ]
        for (name, mode, awake, focusing) in states {
            awake ? store.awake.turnOn(for: 7200) : store.awake.turnOff()
            focusing ? store.focus.start() : store.focus.reset()
            let vm = NotchViewModel()
            vm.mode = mode
            vm.timing = focusing
            vm.focusEditing = name == "13-foco-editar"
            if name == "14-calendario" {
                vm.showCalendar = true
                vm.calendarDay = Calendar.current.date(from: DateComponents(year: 2027, month: 1, day: 14))!
            }
            vm.showMirror = name == "5-espejo"
            if name == "11-lienzo" { vm.page = .canvas }
            if mode == .alert {
                store.reminders.alert = RemindersModel.Item(id: "demo", title: "Llamar al cliente", due: Date(),
                                                            hasTime: true, done: false, list: "Trabajo")
            }
            if mode == .saved {
                store.lastSaved = ClipItem(path: "/System/Library/CoreServices/Finder.app", folder: .personal,
                                           title: "Billete de tren Madrid - Lisboa")
            }
            let view = NotchRootView(vm: vm, store: store)
                .frame(width: 1440, height: mode == .closed ? 60 : (mode == .saved || mode == .alert ? 130 : 480))
                .background(LinearGradient(colors: [Theme.lavender, Color(hex: 0xE6E0EF), Theme.sand],
                                           startPoint: .leading, endPoint: .trailing))
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            if let image = renderer.nsImage, let tiff = image.tiffRepresentation,
               let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
                try? png.write(to: dir.appendingPathComponent("\(name).png"))
            }
        }
        renderOrbGallery(to: dir.appendingPathComponent("8-orbs.png"))
        renderNewOrbs(to: dir.appendingPathComponent("15-orbs-nuevas.png"))
        renderAura(to: dir.appendingPathComponent("16-aura.png"))
        renderMirrorIcon(to: dir.appendingPathComponent("19-espejo.png"))
        let drops = HStack(spacing: 20) {
            DropZone(targeted: false).frame(width: 640, height: 300)
            DropZone(targeted: true, look: CGSize(width: 0, height: 0.8)).frame(width: 640, height: 300)
        }
        .padding(30).background(Color.black)
        let dr = ImageRenderer(content: drops); dr.scale = 2
        if let image = dr.nsImage, let tiff = image.tiffRepresentation,
           let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            try? png.write(to: dir.appendingPathComponent("18-soltar.png"))
        }
        let confirm = HStack(spacing: 30) {
            ConfirmNote(draft: .init(kind: .event, title: "Reunión con el equipo", text: "Reunión con el equipo el miércoles a las 10",
                                     date: SpanishDate.parse("el miércoles a las 10")!.date, hasTime: true), save: { _ in }, discard: {})
            ConfirmNote(draft: .init(kind: .note, title: "Me gusta la idea de poner el pájaro en el icono",
                                     text: "Me gusta la idea de poner el pájaro en el icono", date: Date(), hasTime: true),
                        save: { _ in }, discard: {})
        }
        .padding(40)
        .background(Color.black)
        let cr = ImageRenderer(content: confirm)
        cr.scale = 2
        if let image = cr.nsImage, let tiff = image.tiffRepresentation,
           let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            try? png.write(to: dir.appendingPathComponent("10-confirmar.png"))
        }
        let notes = HStack(spacing: 30) {
            ForEach([NidoStore.VoiceResult(kind: .event, title: "Reunión", when: "mié 9 dic · 10:00"),
                     NidoStore.VoiceResult(kind: .task, title: "Llamar al cliente", when: "Hoy"),
                     NidoStore.VoiceResult(kind: .note, title: "Que el pájaro parpadee al guardar", when: nil)]) { r in
                FlyingNote(result: r, from: CGPoint(x: 110, y: 110), to: .zero, done: {}, still: true)
                    .frame(width: 220, height: 160)
            }
        }
        .padding(30)
        .background(Color.black)
        let nr = ImageRenderer(content: notes)
        nr.scale = 2
        if let image = nr.nsImage, let tiff = image.tiffRepresentation,
           let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            try? png.write(to: dir.appendingPathComponent("9-notitas.png"))
        }
        store.awake.turnOff()
        store.focus.reset()
        return true
    }

    /// All orb options side by side, frozen at one instant.
    static func renderOrbGallery(to url: URL) {
        let gallery = VStack(alignment: .leading, spacing: 28) {
            ForEach([OrbTint.nido, OrbTint.white], id: \.self) { tint in
                HStack(spacing: 22) {
                    ForEach(OrbStyle.allCases) { style in
                        VStack(spacing: 10) {
                            OrbView(style: style, tint: tint, level: 0, listening: true, saving: false)
                                .frame(width: 136, height: 136)
                            Text(style.name).font(Theme.text(15, .medium)).foregroundStyle(.white)
                        }
                    }
                }
            }
        }
        .padding(40)
        .background(Color(hex: 0x2A2733))
        .orbFrozenTime(2.4)
        let renderer = ImageRenderer(content: gallery)
        renderer.scale = 2
        if let image = renderer.nsImage, let tiff = image.tiffRepresentation,
           let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            try? png.write(to: url)
        }
    }

    /// The new orbs side by side, each in a Voz card: at rest and while listening.
    static func renderNewOrbs(to url: URL) {
        let styles: [OrbStyle] = [.composing, .bird, .pearl, .rings, .petals]
        func card(_ style: OrbStyle, listening: Bool) -> some View {
            CardBackground(color: Color(hex: 0x2A2733)) {
                VStack(spacing: 14) {
                    Spacer(minLength: 0)
                    OrbView(style: style, tint: .nido, level: listening ? 0.6 : 0, listening: listening, saving: false)
                        .frame(width: 166, height: 166)
                    Spacer(minLength: 0)
                    Text(listening ? "Te escucho…" : "Dímelo y yo lo ordeno.")
                        .font(Theme.text(13, .regular)).foregroundStyle(.white.opacity(0.55))
                        .padding(.bottom, 18)
                }
            }
            .frame(width: 230, height: 300)
        }
        let view = HStack(alignment: .top, spacing: 18) {
            ForEach(styles) { style in
                VStack(spacing: 12) {
                    Text(style == .composing ? "Ahora · Compone" : style.name)
                        .font(Theme.text(18, .semibold)).foregroundStyle(.white)
                    card(style, listening: false)
                    card(style, listening: true)
                }
            }
        }
        .padding(36)
        .background(Color.black)
        let r = ImageRenderer(content: view)
        r.scale = 2
        if let image = r.nsImage, let tiff = image.tiffRepresentation,
           let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            try? png.write(to: url)
        }
    }

    /// Aura in its Voz card: at rest, and while talking (two voice levels), as in the app.
    static func renderAura(to url: URL) {
        func card(level: CGFloat, listening: Bool, bottom: String, timer: Bool) -> some View {
            let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
            return ZStack(alignment: .top) {
                AuraGround().clipShape(shape)
                GrainOverlay(shape: shape)
                Capsule().fill(Color.white.opacity(0.3)).frame(width: 32, height: 4).padding(.top, 8)
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    AuraOrb(level: level, listening: listening, size: 150).frame(width: 166, height: 166)
                    Spacer(minLength: 0)
                    Group {
                        if timer {
                            Text(bottom).font(Theme.text(14, .medium)).foregroundStyle(.white.opacity(0.95))
                                .lineLimit(2).multilineTextAlignment(.center)
                        } else {
                            Text(bottom).font(Theme.text(13, .regular)).foregroundStyle(.white.opacity(0.65))
                        }
                    }
                    .frame(height: 40)
                }
                .padding(CardMetrics.inset)
            }
            .frame(width: 230, height: 300)
        }
        let view = HStack(spacing: 18) {
            card(level: 0, listening: false, bottom: "Dímelo y yo lo ordeno.", timer: false)
            card(level: 0.15, listening: true, bottom: "Mañana a las diez tengo", timer: true)
            card(level: 0.45, listening: true, bottom: "…tengo reunión con el equipo de diseño", timer: true)
        }
        .padding(36)
        .background(Color.black)
        let r = ImageRenderer(content: view)
        r.scale = 2
        if let image = r.nsImage, let tiff = image.tiffRepresentation,
           let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            try? png.write(to: url)
        }
    }

    /// The mirror icon at toolbar size and large, to check it reads as a mirror.
    static func renderMirrorIcon(to url: URL) {
        let view = HStack(spacing: 30) {
            HandMirrorIcon().foregroundStyle(.white).frame(width: 15, height: 21).frame(width: 44, height: 44)
                .background(Circle().fill(Color.white.opacity(0.12)))
            HandMirrorIcon().foregroundStyle(Theme.ink).frame(width: 15, height: 21).frame(width: 44, height: 44)
                .background(Circle().fill(Color.white))
            HandMirrorIcon().foregroundStyle(.white).frame(width: 64, height: 90)
        }
        .padding(30).background(Color.black)
        let r = ImageRenderer(content: view); r.scale = 3
        if let image = r.nsImage, let tiff = image.tiffRepresentation,
           let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            try? png.write(to: url)
        }
    }
}

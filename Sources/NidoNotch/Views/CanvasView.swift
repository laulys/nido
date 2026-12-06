import AppKit
import SwiftUI

/// «Lienzo»: a free board for the day, like a small Figma board. Notes, photos, files and links
/// sit where you leave them; drag to move, the corner to resize, × or ⌫ to take one off.
/// Double-click the board for a new note; drag the empty board to move around; − + to zoom.
struct CanvasView: View {
    @ObservedObject var canvas: CanvasModel

    @State private var selected: UUID?
    @State private var editing: UUID?
    @State private var pan: CGSize = .zero
    @State private var panLive: CGSize = .zero
    @State private var zoom: CGFloat = 1
    @State private var confirmClear = false
    @State private var keyMonitor: Any?
    @State private var scrollMonitor: Any?
    @State private var pinchMonitor: Any?
    @State private var gestureProbe: Any?
    @State private var lastPinchLog = Date.distantPast
    /// The board's place in the panel, to read trackpad scrolls that happen over it.
    @State private var boardFrame: CGRect = .zero
    static let minZoom: CGFloat = 0.25
    static let maxZoom: CGFloat = 2

    private static let notePalette: [Color] = [Color(hex: 0xE8CFA9), Color(hex: 0xA9CFC4),
                                               Color(hex: 0xB9ABD9), Color(hex: 0xB4C4D6)]
    static func noteColor(_ i: Int) -> Color { notePalette[((i % 4) + 4) % 4] }

    private var offset: CGSize { CGSize(width: pan.width + panLive.width, height: pan.height + panLive.height) }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        ZStack(alignment: .topLeading) {
            // The board: dark, with a faint dot grid that moves with it.
            shape.fill(Color.black.opacity(0.12))
            DotGrid(spacing: 24 * zoom, offset: offset)
                .allowsHitTesting(false)
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture(count: 2, coordinateSpace: .named("board")) { p in
                    let id = canvas.addNote(at: toCanvas(p))
                    selected = id; startEditing(id)
                }
                .simultaneousGesture(TapGesture().onEnded { endEditing(); selected = nil; takeKeys() })
                .gesture(DragGesture(minimumDistance: 3)
                    .onChanged { panLive = $0.translation }
                    .onEnded { v in
                        pan.width += v.translation.width; pan.height += v.translation.height
                        panLive = .zero
                    })

            // What is on it.
            ZStack(alignment: .topLeading) {
                ForEach(canvas.items) { item in
                    CanvasItemView(item: item, canvas: canvas, zoom: zoom,
                                   center: CGPoint(x: item.x * zoom + offset.width, y: item.y * zoom + offset.height),
                                   selected: selected == item.id, editing: editing == item.id,
                                   select: { select(item.id) },
                                   edit: { startEditing(item.id) },
                                   endEdit: { endEditing() })
                        .position(x: item.x, y: item.y)
                        .transition(.scale(scale: 0.8).combined(with: .opacity))
                }
            }
            .frame(width: 1, height: 1, alignment: .topLeading)
            .scaleEffect(zoom, anchor: .topLeading)
            .offset(offset)

            if canvas.items.isEmpty { emptyHint }

            // With something chosen: its tools, in a bar at the bottom of the board (never cut off).
            if let id = selected, editing == nil, let item = canvas.items.first(where: { $0.id == id }) {
                ItemBar(item: item, canvas: canvas)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 12)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            header
        }
        .coordinateSpace(name: "board")
        .background(GeometryReader { g in
            Color.clear
                .onAppear { boardFrame = g.frame(in: .global) }
                .onChange(of: g.frame(in: .global)) { _, f in boardFrame = f }
        })
        .clipShape(shape)
        .overlay(shape.strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
        .onAppear {
            canvas.goToday()
            // ⌫ takes the chosen thing off, esc lets go of it: read straight from the panel's keys,
            // so it works whatever SwiftUI has focused (never while a note is being written).
            guard keyMonitor == nil else { return }
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                guard event.window is NotchPanel, !(event.window?.firstResponder is NSTextView) else { return event }
                switch event.keyCode {
                case 51, 117:
                    guard editing == nil, let id = selected else { return event }
                    withAnimation(.easeOut(duration: 0.14)) { canvas.remove(id) }
                    selected = nil
                    return nil
                case 53:
                    guard selected != nil else { return event }
                    selected = nil
                    return nil
                default:
                    return event
                }
            }
        }
        .onAppear {
            // Read straight from the trackpad and the mouse, like Figma: pinch zooms around the
            // fingers; two fingers move around the board; ⌘ (or ctrl) with two fingers zooms; a
            // mouse wheel zooms (a mouse moves the board by dragging it).
            guard scrollMonitor == nil else { return }
            scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel, .magnify]) { event in
                if event.type == .magnify { logPinch("en Nido, ventana \(event.window.map { String(describing: type(of: $0)) } ?? "ninguna")") }
                // A pinch may come without Nido's window: place it by the pointer.
                if event.type == .magnify, !(event.window is NotchPanel) {
                    guard let p = boardPoint(ofScreen: NSEvent.mouseLocation) else { return event }
                    zoom(to: zoom * (1 + event.magnification), around: p)
                    return nil
                }
                guard event.window is NotchPanel, let content = event.window?.contentView else { return event }
                let p = CGPoint(x: event.locationInWindow.x - boardFrame.minX,
                                y: content.bounds.height - event.locationInWindow.y - boardFrame.minY)
                guard p.x >= 0, p.y >= 0, p.x <= boardFrame.width, p.y <= boardFrame.height else { return event }
                // A note being written scrolls its own text.
                if editing != nil, event.window?.firstResponder is NSTextView { return event }
                if event.type == .magnify {
                    zoom(to: zoom * (1 + event.magnification), around: p)
                    return nil
                }
                let step: CGFloat = event.hasPreciseScrollingDeltas ? 1 : 10
                let mouseWheel = !event.hasPreciseScrollingDeltas
                if mouseWheel || event.modifierFlags.contains(.command) || event.modifierFlags.contains(.control) {
                    zoom(to: zoom * exp(event.scrollingDeltaY * step * 0.01), around: p)
                } else {
                    pan.width += event.scrollingDeltaX * step
                    pan.height += event.scrollingDeltaY * step
                }
                return nil
            }
        }
        .onAppear {
            // Nido is never the active app, and a pinch goes to the active one: listen for it there
            // too, and zoom when the pointer is over the board.
            guard pinchMonitor == nil else { return }
            pinchMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.magnify, .beginGesture, .endGesture, .smartMagnify]) { event in
                logPinch("en otra app (\(event.type.rawValue))")
                guard event.type == .magnify, let p = boardPoint(ofScreen: NSEvent.mouseLocation) else { return }
                zoom(to: zoom * (1 + event.magnification), around: p)
            }
            // What the trackpad sends to Nido itself, to find where a pinch goes.
            if gestureProbe == nil {
                gestureProbe = NSEvent.addLocalMonitorForEvents(matching: [.beginGesture, .endGesture, .smartMagnify, .rotate, .swipe]) { event in
                    logPinch("gesto \(event.type.rawValue) en Nido (activa \(NSApp.isActive ? "sí" : "no"), clave \(event.window?.isKeyWindow == true ? "sí" : "no"))")
                    return event
                }
            }
        }
        .onDisappear {
            if let scrollMonitor { NSEvent.removeMonitor(scrollMonitor) }
            scrollMonitor = nil
            if let pinchMonitor { NSEvent.removeMonitor(pinchMonitor) }
            pinchMonitor = nil
            if let gestureProbe { NSEvent.removeMonitor(gestureProbe) }
            gestureProbe = nil
            endEditing()
            canvas.saveNow()
            if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
            keyMonitor = nil
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: canvas.items.count)
        // Another day: nothing stays chosen or half-written, and the board starts centred.
        .onChange(of: canvas.day) { _, _ in
            editing = nil; selected = nil; pan = .zero
        }
        // Something taken off (× or ⌫): it is no longer chosen.
        .onChange(of: canvas.items.map(\.id)) { _, ids in
            if let s = selected, !ids.contains(s) { selected = nil }
            if let e = editing, !ids.contains(e) { editing = nil }
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 8) {
            HStack(spacing: 2) {
                small("chevron.left", help: "Día anterior") { switchDay(-1) }
                Button { canvas.goToday() } label: {
                    Text(dayLabel)
                        .font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.9))
                        .padding(.horizontal, 6)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.nido)
                .help("Volver a hoy")
                .accessibilityLabel("\(dayLabel). Volver a hoy")
                small("chevron.right", help: "Día siguiente") { switchDay(1) }
            }
            .padding(3)
            .background(Capsule().fill(Color.black.opacity(0.35)))

            Spacer()

            HStack(spacing: 2) {
                label("note.text.badge.plus", "Nota", help: "Nueva nota") {
                    let id = canvas.addNote()
                    selected = id; startEditing(id)
                }
                label("plus.rectangle.on.folder", "Añadir", help: "Añadir fotos o archivos") { addFiles() }
                label("doc.on.clipboard", "Pegar", help: "Pegar lo copiado") { canvas.paste() }
            }
            .padding(3)
            .background(Capsule().fill(Color.black.opacity(0.35)))

            HStack(spacing: 0) {
                small("minus", help: "Alejar (también pellizcando, con ⌘ y dos dedos o con la rueda del ratón)") { setZoom(zoom / 1.25) }
                Text("\(Int((zoom * 100).rounded())) %")
                    .font(.system(size: 11, weight: .semibold)).monospacedDigit()
                    .foregroundStyle(.white.opacity(0.75))
                    .frame(width: 40)
                    .onTapGesture { setZoom(1); withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { pan = .zero } }
                    .help("Volver al 100 % y al centro")
                small("plus", help: "Acercar") { setZoom(zoom * 1.25) }
            }
            .padding(3)
            .background(Capsule().fill(Color.black.opacity(0.35)))

            if !canvas.items.isEmpty {
                Button {
                    if confirmClear {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { canvas.clear() }
                        confirmClear = false; selected = nil
                    } else {
                        confirmClear = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { confirmClear = false }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "trash").font(.system(size: 11, weight: .semibold))
                        if confirmClear { Text("¿Vaciar?").font(.system(size: 12, weight: .semibold)) }
                    }
                    .foregroundStyle(confirmClear ? Theme.ink : .white.opacity(0.85))
                    .padding(.horizontal, confirmClear ? 11 : 0)
                    .frame(minWidth: 30, minHeight: 30)
                    .background(Capsule().fill(confirmClear ? Theme.sand : Color.black.opacity(0.35)))
                    .contentShape(Capsule())
                }
                .buttonStyle(.nido)
                .help("Vaciar el lienzo de este día (todo va a la Papelera)")
                .animation(.spring(response: 0.3, dampingFraction: 0.8), value: confirmClear)
            }
        }
        .padding(10)
    }

    private func small(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 11, weight: .bold))
                .foregroundStyle(.white.opacity(0.85))
                .frame(width: 26, height: 26)
                .contentShape(Circle())
        }
        .buttonStyle(.nido)
        .help(help)
    }

    private func label(_ symbol: String, _ title: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: 11, weight: .semibold))
                Text(title).font(.system(size: 12, weight: .semibold))
            }
            .foregroundStyle(.white.opacity(0.9))
            .padding(.horizontal, 10).frame(height: 26)
            .contentShape(Capsule())
        }
        .buttonStyle(.nido)
        .help(help)
    }

    private var emptyHint: some View {
        VStack(spacing: 8) {
            MiniCollage().frame(width: 74, height: 56)
            Text("Tu lienzo").font(Theme.text(17, .semibold)).foregroundStyle(.white)
            Text("Arrastra fotos, archivos, enlaces o texto. Doble clic para escribir una nota.")
                .font(Theme.text(13)).foregroundStyle(.white.opacity(0.55))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
    }

    private var dayLabel: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "es_ES")
        f.dateFormat = "EEEE d MMM"
        let text = f.string(from: canvas.day).replacingOccurrences(of: ".", with: "")
        if canvas.isToday { return "Hoy · \(text)" }
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    // MARK: Actions

    private func toCanvas(_ p: CGPoint) -> CGPoint {
        CGPoint(x: (p.x - offset.width) / zoom, y: (p.y - offset.height) / zoom)
    }

    /// A point on screen in board coordinates, or nil if it is not over the board.
    private func boardPoint(ofScreen point: NSPoint) -> CGPoint? {
        guard let panel = NSApp.windows.first(where: { $0 is NotchPanel }), let content = panel.contentView else { return nil }
        let inWindow = panel.convertPoint(fromScreen: point)
        let p = CGPoint(x: inWindow.x - boardFrame.minX, y: content.bounds.height - inWindow.y - boardFrame.minY)
        guard p.x >= 0, p.y >= 0, p.x <= boardFrame.width, p.y <= boardFrame.height else { return nil }
        return p
    }

    /// One line a second at most: where pinches arrive (to check they reach the board).
    private func logPinch(_ whereTo: String) {
        guard Date().timeIntervalSince(lastPinchLog) > 0.5 else { return }
        lastPinchLog = Date()
        Diag.log("Lienzo: pellizco \(whereTo)")
    }

    /// − and +: zoom around the middle of the board.
    private func setZoom(_ z: CGFloat) {
        let middle = CGPoint(x: boardFrame.width / 2, y: boardFrame.height / 2)
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { zoom(to: z, around: middle) }
    }

    /// Changes the zoom keeping the canvas point under `p` (board coordinates) where it is.
    private func zoom(to z: CGFloat, around p: CGPoint) {
        let nz = min(Self.maxZoom, max(Self.minZoom, z))
        let c = toCanvas(p)
        zoom = nz
        pan = CGSize(width: p.x - c.x * nz - panLive.width, height: p.y - c.y * nz - panLive.height)
    }

    private func switchDay(_ by: Int) {
        endEditing(); selected = nil
        withAnimation(.easeOut(duration: 0.2)) { canvas.go(by: by); pan = .zero }
    }

    private func select(_ id: UUID) {
        if editing != id { endEditing() }
        selected = id
        canvas.bringToFront(id)
        takeKeys()
    }

    private func startEditing(_ id: UUID) {
        NSApp.windows.first { $0 is NotchPanel }?.makeKey()
        selected = id
        editing = id
    }

    private func endEditing() {
        guard let id = editing else { return }
        editing = nil
        // An empty note is dropped instead of left behind.
        if let item = canvas.items.first(where: { $0.id == id }), item.kind == .note,
           item.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            canvas.remove(id)
            if selected == id { selected = nil }
        }
        takeKeys()
    }

    /// The board listens for ⌫ and esc.
    private func takeKeys() {
        NSApp.windows.first { $0 is NotchPanel }?.makeKey()
    }

    private func addFiles() {
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.message = "Elige fotos o archivos para el lienzo"
        if panel.runModal() == .OK { canvas.add(urls: panel.urls) }
    }
}

// MARK: - One thing on the board

private struct CanvasItemView: View {
    let item: CanvasItem
    @ObservedObject var canvas: CanvasModel
    let zoom: CGFloat
    /// Its middle on the board (for turning it with the handle).
    let center: CGPoint
    let selected: Bool
    let editing: Bool
    let select: () -> Void
    let edit: () -> Void
    let endEdit: () -> Void

    @State private var drag: CGSize = .zero
    @State private var dragging = false
    /// Centre (origin) and size when a resize began.
    @State private var startFrame: CGRect?
    @State private var image: NSImage?
    @State private var hover = false
    @State private var turning = false
    @FocusState private var textFocused: Bool

    private var corner: CGFloat { item.kind == .image ? 10 : 14 }
    /// Photos and files can be mirrored and turned upside down; a note keeps its text readable.
    private var canFlip: Bool { item.kind == .image || item.kind == .file }
    private var angle: Double { item.rotation + (dragging || editing || turning ? 0 : item.tilt) }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)
        content
            .scaleEffect(x: canFlip && item.flipX ? -1 : 1, y: canFlip && item.flipY ? -1 : 1)
            .frame(width: item.w, height: item.h)
            .clipShape(shape)
            .overlay(shape.strokeBorder(selected ? Theme.sand : Color.white.opacity(item.kind == .note ? 0 : 0.14),
                                        lineWidth: selected ? 2 : 1))
            // Flat on the board, like Figma: only a faint lift while it is being moved.
            .shadow(color: .black.opacity(dragging ? 0.22 : 0), radius: dragging ? 8 : 0, y: dragging ? 4 : 0)
            .overlay(alignment: .topLeading) { if selected && !editing { deleteButton } }
            .overlay(alignment: .bottomTrailing) { if selected { resizeHandle } }
            .overlay(alignment: .top) { if selected && !editing { turnHandle } }
            .rotationEffect(.degrees(angle))
            .scaleEffect(dragging ? 1.03 : 1)
            .offset(drag)
            .onHover { hover = $0 }
            // One click chooses it at once (not after waiting to see if a second click comes);
            // a double click still opens or edits it.
            .onTapGesture(count: 2) { openOrEdit() }
            .simultaneousGesture(TapGesture().onEnded { select() })
            .gesture(editing ? nil : moveGesture)
            .animation(.spring(response: 0.28, dampingFraction: 0.75), value: dragging)
            .animation(.spring(response: 0.28, dampingFraction: 0.8), value: selected)
            .task(id: item.file) { await loadImage() }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder private var content: some View {
        switch item.kind {
        case .note:
            let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
            ZStack(alignment: .topLeading) {
                shape.fill(CanvasView.noteColor(item.tint))
                GrainOverlay(shape: shape, amount: 0.2)
                if editing {
                    TextEditor(text: Binding(get: { item.text },
                                             set: { t in canvas.update(item.id) { $0.text = t } }))
                        .font(Theme.text(14, .medium))
                        .foregroundStyle(Theme.ink)
                        .scrollContentBackground(.hidden)
                        .scrollIndicators(.never)
                        .focused($textFocused)
                        .padding(8)
                        .onAppear { DispatchQueue.main.async { textFocused = true } }
                        .onExitCommand { endEdit() }
                } else {
                    Text(item.text.isEmpty ? "Escribe algo…" : item.text)
                        .font(Theme.text(14, .medium))
                        .foregroundStyle(Theme.ink.opacity(item.text.isEmpty ? 0.45 : 0.9))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .padding(13)
                }
            }
        case .image:
            ZStack {
                Color.white.opacity(0.08)
                if let image { Image(nsImage: image).resizable().scaledToFill() }
            }
        case .file:
            ZStack(alignment: .bottom) {
                Color.white.opacity(0.1)
                VStack(spacing: 8) {
                    Group {
                        if let image { Image(nsImage: image).resizable().scaledToFit() }
                        else { Image(systemName: "doc").font(.system(size: 30)).foregroundStyle(.white.opacity(0.6)) }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, 16).padding(.top, 14)
                    Text(item.name ?? item.file ?? "Archivo")
                        .font(.system(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.9))
                        .lineLimit(2).multilineTextAlignment(.center)
                        .padding(.horizontal, 10).padding(.bottom, 10)
                }
            }
        case .link:
            let url = URL(string: item.text)
            HStack(spacing: 10) {
                Image(systemName: "link")
                    .font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.ink)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(Theme.sand))
                VStack(alignment: .leading, spacing: 2) {
                    Text((url?.host ?? "Enlace").replacingOccurrences(of: "www.", with: ""))
                        .font(.system(size: 13, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                    Text(item.text).font(.system(size: 10.5)).foregroundStyle(.white.opacity(0.55)).lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.white.opacity(0.1))
        }
    }

    /// ×: goes at the first click. A high-priority tap, so it never waits on the item's own
    /// double click; the item shrinks away in a blink.
    private var deleteButton: some View {
        Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundStyle(.white)
            .rotationEffect(.degrees(-angle))
            .frame(width: 22, height: 22)
            .background(Circle().fill(Color.black.opacity(0.75)))
            .overlay(Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
            .contentShape(Circle().inset(by: -4))
            .highPriorityGesture(TapGesture().onEnded {
                withAnimation(.easeOut(duration: 0.14)) { canvas.remove(item.id) }
            })
            .help("Quitar del lienzo")
            .accessibilityElement()
            .accessibilityLabel("Quitar del lienzo")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { withAnimation(.easeOut(duration: 0.14)) { canvas.remove(item.id) } }
            .offset(x: -9, y: -9)
    }

    private var resizeHandle: some View {
        Circle().fill(Color.white)
            .overlay(Circle().strokeBorder(Theme.sand, lineWidth: 2))
            .frame(width: 14, height: 14)
            .offset(x: 6, y: 6)
            .contentShape(Circle().inset(by: -6))
            .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .named("board"))
                .onChanged { v in
                    let start = startFrame ?? CGRect(x: item.x, y: item.y, width: item.w, height: item.h)
                    if startFrame == nil { startFrame = start }
                    // The pull, measured along the item's own sides when it is turned.
                    let a = angle * .pi / 180
                    let tx = v.translation.width / zoom, ty = v.translation.height / zoom
                    let lx = tx * cos(-a) - ty * sin(-a), ly = tx * sin(-a) + ty * cos(-a)
                    let minW: CGFloat = item.kind == .link ? 150 : 70, minH: CGFloat = item.kind == .link ? 60 : 56
                    var w = max(minW, start.width + lx)
                    var h = max(minH, start.height + ly)
                    if item.kind == .image {
                        // One scale for both sides, so a photo keeps its shape at any size.
                        let s = min(max(w / start.width, minW / start.width), 900 / start.width, 700 / start.height)
                        w = start.width * s; h = start.height * s
                    } else {
                        w = min(w, 900); h = min(h, 700)
                    }
                    // The opposite corner stays where it is: the centre moves by half the change.
                    let dw = (w - start.width) / 2, dh = (h - start.height) / 2
                    canvas.update(item.id) {
                        $0.w = w; $0.h = h
                        $0.x = start.minX + dw * cos(a) - dh * sin(a)
                        $0.y = start.minY + dw * sin(a) + dh * cos(a)
                    }
                }
                .onEnded { _ in startFrame = nil })
            .help("Cambiar el tamaño")
    }

    /// A small round handle on a stem above the top edge: drag it round to turn freely.
    /// Straight angles catch it; hold ⇧ to turn in 15° steps.
    private var turnHandle: some View {
        VStack(spacing: 0) {
            Image(systemName: "arrow.clockwise")
                .font(.system(size: 8, weight: .bold)).foregroundStyle(Theme.ink)
                .frame(width: 18, height: 18)
                .background(Circle().fill(Color.white))
                .overlay(Circle().strokeBorder(Theme.sand, lineWidth: 2))
            Rectangle().fill(Theme.sand).frame(width: 2, height: 12)
        }
        .offset(y: -30)
        .contentShape(Rectangle().offset(y: -30))
        .highPriorityGesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("board"))
            .onChanged { v in
                if !turning { turning = true; canvas.update(item.id) { $0.tilt = 0 } }
                var a = atan2(v.location.y - center.y, v.location.x - center.x) * 180 / .pi + 90
                if NSEvent.modifierFlags.contains(.shift) {
                    a = (a / 15).rounded() * 15
                } else {
                    let straight = (a / 90).rounded() * 90
                    if abs(a - straight) < 5 { a = straight }
                }
                if a > 180 { a -= 360 }
                canvas.update(item.id) { $0.rotation = a }
            }
            .onEnded { _ in turning = false })
        .help("Girar: arrastra (⇧ para pasos de 15°)")
    }

    private var moveGesture: some Gesture {
        DragGesture(minimumDistance: 2, coordinateSpace: .named("board"))
            .onChanged { v in
                if !dragging { dragging = true; select() }
                drag = CGSize(width: v.translation.width / zoom, height: v.translation.height / zoom)
            }
            .onEnded { v in
                let dx = v.translation.width / zoom, dy = v.translation.height / zoom
                canvas.update(item.id) { $0.x += dx; $0.y += dy }
                var t = Transaction(); t.disablesAnimations = true
                withTransaction(t) { drag = .zero }
                dragging = false
            }
    }

    private func openOrEdit() {
        switch item.kind {
        case .note: edit()
        case .link: if let url = URL(string: item.text) { NSWorkspace.shared.open(url) }
        case .image, .file: if let url = canvas.url(of: item) { NSWorkspace.shared.open(url) }
        }
    }

    private func loadImage() async {
        guard let url = canvas.url(of: item) else { image = nil; return }
        switch item.kind {
        case .image: image = NSImage(contentsOf: url)
        case .file: image = await ClipThumbnail.make(for: url, size: 120)
        default: image = nil
        }
    }

    private var accessibilityText: String {
        switch item.kind {
        case .note: return "Nota: \(item.text)"
        case .image: return "Foto \(item.name ?? "")"
        case .file: return "Archivo \(item.name ?? "")"
        case .link: return "Enlace \(item.text)"
        }
    }
}

/// The chosen item's tools: turn left, turn right, and for photos upside down and mirror;
/// for notes, the four colours.
private struct ItemBar: View {
    let item: CanvasItem
    @ObservedObject var canvas: CanvasModel

    private var canFlip: Bool { item.kind == .image || item.kind == .file }

    var body: some View {
        HStack(spacing: 2) {
            if item.kind == .note {
                ForEach(0..<4) { i in
                    Circle().fill(CanvasView.noteColor(i))
                        .frame(width: 16, height: 16)
                        .overlay(Circle().strokeBorder(Color.white, lineWidth: item.tint == i ? 2 : 0))
                        .frame(width: 24, height: 26)
                        .contentShape(Rectangle())
                        .highPriorityGesture(TapGesture().onEnded { canvas.update(item.id) { $0.tint = i } })
                }
                Rectangle().fill(Color.white.opacity(0.2)).frame(width: 1, height: 16).padding(.horizontal, 3)
            }
            barButton("rotate.left", "Girar a la izquierda") { turn(by: -90) }
            barButton("rotate.right", "Girar a la derecha") { turn(by: 90) }
            if canFlip {
                barButton("arrow.up.and.down.righttriangle.up.righttriangle.down", "Poner boca abajo", on: item.flipY) {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { canvas.update(item.id) { $0.flipY.toggle() } }
                }
                barButton("arrow.left.and.right.righttriangle.left.righttriangle.right", "Darle la vuelta (espejo)", on: item.flipX) {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { canvas.update(item.id) { $0.flipX.toggle() } }
                }
            }
        }
        .padding(.horizontal, 5).frame(height: 32)
        .background(Capsule().fill(Color.black.opacity(0.72)))
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
        .fixedSize()
    }

    private func barButton(_ symbol: String, _ help: String, on: Bool = false, action: @escaping () -> Void) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(on ? Theme.ink : .white.opacity(0.9))
            .frame(width: 28, height: 24)
            .background(Capsule().fill(on ? Theme.sand : Color.clear))
            .contentShape(Rectangle())
            .highPriorityGesture(TapGesture().onEnded(action))
            .help(help)
            .accessibilityElement()
            .accessibilityLabel(help)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
    }

    /// A quarter turn, landing on a straight angle.
    private func turn(by step: Double) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            canvas.update(item.id) { it in
                it.rotation = ((it.rotation / 90).rounded() * 90) + step
                it.tilt = 0
            }
        }
    }

}

// MARK: - Pieces

/// Faint dots, like a design board, that slide with the board.
private struct DotGrid: View {
    var spacing: CGFloat
    var offset: CGSize

    var body: some View {
        Canvas { ctx, size in
            let s = max(8, spacing)
            let ox = offset.width.truncatingRemainder(dividingBy: s)
            let oy = offset.height.truncatingRemainder(dividingBy: s)
            var y = oy - s
            while y < size.height + s {
                var x = ox - s
                while x < size.width + s {
                    ctx.fill(Path(ellipseIn: CGRect(x: x - 1, y: y - 1, width: 2, height: 2)),
                             with: .color(.white.opacity(0.1)))
                    x += s
                }
                y += s
            }
        }
    }
}

/// Three small tilted cards: the canvas in miniature, for the empty board and the drop card.
struct MiniCollage: View {
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack {
                card(Color(hex: 0xB9ABD9)).frame(width: w * 0.46, height: h * 0.62)
                    .rotationEffect(.degrees(-9)).offset(x: -w * 0.24, y: h * 0.05)
                card(Color(hex: 0xB4C4D6)).frame(width: w * 0.44, height: h * 0.6)
                    .rotationEffect(.degrees(7)).offset(x: w * 0.24, y: -h * 0.04)
                card(Color(hex: 0xE8CFA9)).frame(width: w * 0.48, height: h * 0.66)
                    .overlay(VStack(alignment: .leading, spacing: h * 0.07) {
                        ForEach(0..<3) { i in
                            Capsule().fill(Theme.ink.opacity(0.35)).frame(width: w * (i == 2 ? 0.18 : 0.3), height: max(1.5, h * 0.035))
                        }
                    })
                    .rotationEffect(.degrees(-2)).offset(y: h * 0.02)
            }
            .frame(width: w, height: h)
        }
    }

    private func card(_ c: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        return shape.fill(c)
            .overlay(GrainOverlay(shape: shape, amount: 0.2))
            .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
    }
}

import AppKit
import QuickLookThumbnailing
import SwiftUI

enum ClipThumbnail {
    static func make(for url: URL, size: CGFloat) async -> NSImage? {
        let request = QLThumbnailGenerator.Request(
            fileAt: url, size: CGSize(width: size, height: size * 1.2), scale: 2, representationTypes: .thumbnail)
        if let rep = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request) {
            return rep.nsImage
        }
        return NSWorkspace.shared.icon(forFile: url.path)
    }
}

/// What kind of thing a clip is, for the shelf's filters and how its card is drawn.
enum ClipKind: String, CaseIterable, Identifiable {
    case all = "Todo", images = "Imágenes", text = "Texto", files = "Archivos"
    var id: String { rawValue }

    static func of(_ clip: ClipItem) -> ClipKind {
        let ext = clip.url.pathExtension.lowercased()
        if ["png", "jpg", "jpeg", "heic", "gif", "tiff", "webp", "bmp"].contains(ext) { return .images }
        if ["txt", "md"].contains(ext) { return .text }
        return .files
    }
}

/// Clips as a shelf: big previews in a row (photos as photos, text as a note, documents with their
/// first page and a badge). Filter by kind;
/// use the keys: ← → choose, ↩ copy, ⇥ change kind, ⌫ send to the Trash.
struct ClipsView: View {
    @ObservedObject var store: NidoStore
    @State private var kind: ClipKind = .all
    @State private var selected: UUID?
    @State private var copied: UUID?
    @FocusState private var focused: Bool

    private var shown: [ClipItem] {
        store.clips.filter { kind == .all || ClipKind.of($0) == kind }
    }

    var body: some View {
        if store.clips.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "square.stack").font(.system(size: 28, weight: .medium)).foregroundStyle(.white.opacity(0.6))
                Text("Clips está vacío").font(Theme.text(17, .semibold)).foregroundStyle(.white)
                Text("Aquí llegan tus capturas y lo que añadas con el clip.")
                    .font(Theme.text(13)).foregroundStyle(.white.opacity(0.6))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(alignment: .leading, spacing: 12) {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 16) {
                            ForEach(shown) { clip in
                                ShelfCard(clip: clip, store: store, selected: clip.id == selected, copied: clip.id == copied)
                                    .id(clip.id)
                                    .onTapGesture(count: 2) { NSWorkspace.shared.open(clip.url) }
                                    .onTapGesture { select(clip.id) }
                            }
                            if shown.isEmpty {
                                Text("Nada de este tipo todavía.")
                                    .font(Theme.text(15)).foregroundStyle(.white.opacity(0.6))
                                    .frame(height: 190)
                            }
                        }
                        .padding(.horizontal, 4).padding(.top, 4)
                    }
                    .onChange(of: selected) { _, id in
                        if let id { withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(id, anchor: .center) } }
                    }
                }
                HStack {
                    HStack(spacing: 2) {
                        ForEach(ClipKind.allCases) { k in
                            Button { withAnimation(.easeOut(duration: 0.15)) { kind = k } } label: {
                                Text(k.rawValue).font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(kind == k ? Theme.text : .white.opacity(0.75))
                                    .padding(.horizontal, 12).frame(height: 28)
                                    .background(Capsule().fill(kind == k ? Color.white.opacity(0.92) : .clear))
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.nido)
                        }
                    }
                    .padding(3)
                    .background(Capsule().fill(Color.white.opacity(0.1)))
                    Spacer()
                    Text("← → elegir · ↩ copiar · ⇥ tipos · ⌫ a la papelera")
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(.white.opacity(0.45))
                    Button { NSWorkspace.shared.open(NidoStore.clipsFolder) } label: {
                        Image(systemName: "folder").font(.system(size: 13, weight: .medium)).foregroundStyle(.white.opacity(0.7))
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.nido)
                    .help("Abrir en Finder")
                }
            }
            .focusable()
            .focused($focused)
            .focusEffectDisabled()
            .onAppear {
                // The notch takes the keyboard so the arrows and ↩ work straight away.
                NSApp.windows.first { $0 is NotchPanel }?.makeKey()
                focused = true
                if selected == nil { selected = shown.first?.id }
            }
            .onChange(of: kind) { _, _ in selected = shown.first?.id }
            .onKeyPress(.leftArrow) { step(-1); return .handled }
            .onKeyPress(.rightArrow) { step(1); return .handled }
            .onKeyPress(.tab) {
                let all = ClipKind.allCases
                if let i = all.firstIndex(of: kind) { withAnimation(.easeOut(duration: 0.15)) { kind = all[(i + 1) % all.count] } }
                return .handled
            }
            .onKeyPress(.return) { copySelected(); return .handled }
            .onKeyPress(.delete) { trashSelected(); return .handled }
            .onKeyPress(.deleteForward) { trashSelected(); return .handled }
        }
    }

    private func select(_ id: UUID) {
        selected = id
        focused = true
    }

    private func step(_ d: Int) {
        let items = shown
        guard !items.isEmpty else { return }
        let i = items.firstIndex { $0.id == selected } ?? 0
        selected = items[max(0, min(items.count - 1, i + d))].id
    }

    /// ↩: the file (or, for a note, its text) goes to the clipboard, ready to paste anywhere.
    private func copySelected() {
        guard let clip = shown.first(where: { $0.id == selected }) else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        if ClipKind.of(clip) == .text, let text = try? String(contentsOf: clip.url, encoding: .utf8) {
            pb.setString(text, forType: .string)
        } else {
            pb.writeObjects([clip.url as NSURL])
        }
        Diag.log("Clips: copiado «\(clip.name)»")
        withAnimation(.easeOut(duration: 0.15)) { copied = clip.id }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { withAnimation { if copied == clip.id { copied = nil } } }
    }

    /// ⌫: to the Trash (it can be put back from there); the next one is selected.
    private func trashSelected() {
        let items = shown
        guard let i = items.firstIndex(where: { $0.id == selected }) else { return }
        let clip = items[i]
        Diag.log("Clips: a la papelera «\(clip.name)»")
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { store.removeClip(clip) }
        let rest = shown
        selected = rest.isEmpty ? nil : rest[min(i, rest.count - 1)].id
    }
}

/// One card on the shelf, drawn for its kind, with its name underneath.
struct ShelfCard: View {
    let clip: ClipItem
    @ObservedObject var store: NidoStore
    let selected: Bool
    let copied: Bool
    @State private var thumbnail: NSImage?
    @State private var text: String?

    private var kind: ClipKind { ClipKind.of(clip) }

    var body: some View {
        VStack(spacing: 8) {
            ZStack(alignment: .topLeading) {
                preview
                    .frame(width: 232, height: 158)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                if copied {
                    Label("Copiado", systemImage: "checkmark")
                        .font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 10).frame(height: 26)
                        .background(Capsule().fill(Theme.ink.opacity(0.85)))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
            }
            .frame(width: 232, height: 158)
            .padding(4)
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.white.opacity(selected ? 0.95 : 0), lineWidth: 2.5))
            Text(clip.name).font(Theme.text(14, .medium)).foregroundStyle(.white).lineLimit(1)
                .frame(width: 232)
        }
        .contentShape(Rectangle())
        .onDrag { NSItemProvider(contentsOf: clip.url) ?? NSItemProvider() }
        .contextMenu {
            Button("Abrir") { NSWorkspace.shared.open(clip.url) }
            Button("Mostrar en Finder") { NSWorkspace.shared.activateFileViewerSelecting([clip.url]) }
            Divider()
            Button("Mandar a la papelera", role: .destructive) { store.removeClip(clip) }
        }
        .task(id: clip.path) {
            if kind == .text {
                text = (try? String(contentsOf: clip.url, encoding: .utf8)).map { String($0.prefix(160)) }
            } else {
                thumbnail = await ClipThumbnail.make(for: clip.url, size: 240)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(clip.name)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder private var preview: some View {
        switch kind {
        case .text:
            // A note: the text itself on Nido's sand.
            ZStack(alignment: .topLeading) {
                Theme.cardNote
                GrainOverlay(shape: Rectangle())
                Text(text ?? clip.name).font(Theme.text(15, .medium)).foregroundStyle(Theme.text)
                    .lineLimit(5).padding(.horizontal, 14).padding(.top, 36)
            }
        case .images:
            ZStack {
                Color.white.opacity(0.08)
                if let thumbnail { Image(nsImage: thumbnail).resizable().scaledToFill() }
            }
        default:
            // A document: its first page on white, with a badge for the type.
            ZStack(alignment: .bottomTrailing) {
                Color.white
                if let thumbnail {
                    Image(nsImage: thumbnail).resizable().scaledToFit().padding(.top, 30).padding(.horizontal, 30).padding(.bottom, 6)
                }
                Text(clip.url.pathExtension.uppercased().prefix(4))
                    .font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                    .padding(.horizontal, 7).frame(height: 20)
                    .background(RoundedRectangle(cornerRadius: 5).fill(Color(hex: 0xE07F5A)))
                    .padding(10)
            }
        }
    }
}

import AppKit
import Foundation

/// One thing on the day's canvas: a note, a photo, a file or a link, placed where it was left.
struct CanvasItem: Codable, Identifiable, Equatable {
    enum Kind: String, Codable { case note, image, file, link }

    var id = UUID()
    var kind: Kind
    /// Centre, in canvas points.
    var x: Double
    var y: Double
    var w: Double
    var h: Double
    /// A note's text, or a link's address.
    var text: String = ""
    /// Its copy in the day's folder (photos and files).
    var file: String? = nil
    /// The original file name, shown under a file.
    var name: String? = nil
    /// Which of the four note colours.
    var tint: Int = 0
    /// A small tilt, so it reads as a collage and not a grid.
    var tilt: Double = 0
    /// Turned by hand, in degrees (on top of the tilt).
    var rotation: Double = 0
    /// Mirrored left–right, and upside down (photos and files).
    var flipX = false
    var flipY = false
}

extension CanvasItem {
    /// Boards saved before turning and flipping existed have no such keys: read them as zero.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        kind = try c.decode(Kind.self, forKey: .kind)
        x = try c.decode(Double.self, forKey: .x)
        y = try c.decode(Double.self, forKey: .y)
        w = try c.decode(Double.self, forKey: .w)
        h = try c.decode(Double.self, forKey: .h)
        text = try c.decodeIfPresent(String.self, forKey: .text) ?? ""
        file = try c.decodeIfPresent(String.self, forKey: .file)
        name = try c.decodeIfPresent(String.self, forKey: .name)
        tint = try c.decodeIfPresent(Int.self, forKey: .tint) ?? 0
        tilt = try c.decodeIfPresent(Double.self, forKey: .tilt) ?? 0
        rotation = try c.decodeIfPresent(Double.self, forKey: .rotation) ?? 0
        flipX = try c.decodeIfPresent(Bool.self, forKey: .flipX) ?? false
        flipY = try c.decodeIfPresent(Bool.self, forKey: .flipY) ?? false
    }
}

/// The canvas of a day: a free board for notes, photos, files and links, like a small Figma board.
/// Each day is kept in its own folder (`Lienzo/2026-12-06/`): the board and copies of what was
/// dropped, so moving or deleting the originals never empties it.
final class CanvasModel: ObservableObject {
    @Published private(set) var day: Date = Calendar.current.startOfDay(for: Date())
    @Published var items: [CanvasItem] = []

    private var saveWork: DispatchWorkItem?
    private var cascade = 0

    static var root: URL {
        let dir = NidoStore.folder.appendingPathComponent("Lienzo", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private static let stamp: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    var dayFolder: URL {
        Self.root.appendingPathComponent(Self.stamp.string(from: day), isDirectory: true)
    }

    private var boardFile: URL { dayFolder.appendingPathComponent("lienzo.json") }

    var isToday: Bool { Calendar.current.isDateInToday(day) }

    init() {
        if DesignPreview.isActive { day = DesignPreview.calendar.startOfDay(for: DesignPreview.now); return }
        load()
    }

    // MARK: Days

    func go(by days: Int) {
        dropEmptyNotes()
        saveNow()
        day = Calendar.current.date(byAdding: .day, value: days, to: day) ?? day
        load()
    }

    func goToday() {
        guard !isToday else { return }
        dropEmptyNotes()
        saveNow()
        day = Calendar.current.startOfDay(for: Date())
        load()
    }

    private func load() {
        guard !DesignPreview.isActive else { return }
        defer { cascade = items.count }
        guard let data = try? Data(contentsOf: boardFile) else { items = []; return }
        // Item by item: one it cannot read is skipped, the rest of the board stays.
        if let saved = try? JSONDecoder().decode([Lenient].self, from: data) {
            items = saved.compactMap(\.item)
            return
        }
        // Not readable at all: keep the file aside instead of saving an empty board over it.
        let aside = dayFolder.appendingPathComponent("lienzo.roto-\(Int(Date().timeIntervalSince1970)).json")
        try? FileManager.default.moveItem(at: boardFile, to: aside)
        Diag.log("Lienzo: no pude leer \(boardFile.lastPathComponent); guardado aparte como \(aside.lastPathComponent)")
        items = []
    }

    /// Reads one item, or nothing if it cannot.
    private struct Lenient: Decodable {
        let item: CanvasItem?
        init(from decoder: Decoder) throws { item = try? CanvasItem(from: decoder) }
    }

    /// A note left without text is not kept.
    private func dropEmptyNotes() {
        items.removeAll { $0.kind == .note && $0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    private func scheduleSave() {
        saveWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.saveNow() }
        saveWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    func saveNow() {
        guard !DesignPreview.isActive else { return }
        saveWork?.cancel()
        // An empty day that was only looked at leaves nothing behind.
        if items.isEmpty && !FileManager.default.fileExists(atPath: boardFile.path) { return }
        try? FileManager.default.createDirectory(at: dayFolder, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(items) { try? data.write(to: boardFile, options: .atomic) }
    }

    func url(of item: CanvasItem) -> URL? {
        item.file.map { dayFolder.appendingPathComponent($0) }
    }

    // MARK: Adding

    /// Where the next thing lands when there is no drop point: near the middle, a little apart
    /// from the last one.
    private func nextSpot() -> CGPoint {
        let steps: [CGPoint] = [CGPoint(x: 0, y: 0), CGPoint(x: 150, y: -20), CGPoint(x: -150, y: 20),
                                CGPoint(x: 290, y: 10), CGPoint(x: -290, y: -10), CGPoint(x: 70, y: 40)]
        let s = steps[cascade % steps.count]
        let round = Double(cascade / steps.count) * 18
        cascade += 1
        return CGPoint(x: 520 + s.x + round, y: 150 + s.y + round)
    }

    private func tilt() -> Double { Double.random(in: -2.5...2.5) }

    @discardableResult
    func addNote(at point: CGPoint? = nil, text: String = "") -> UUID {
        let p = point ?? nextSpot()
        let item = CanvasItem(kind: .note, x: p.x, y: p.y, w: 168, h: 140, text: text,
                              tint: items.filter { $0.kind == .note }.count % 4, tilt: tilt())
        items.append(item)
        scheduleSave()
        return item.id
    }

    /// Files are copied into the day's folder (or moved, if they were only written for this drop,
    /// in «Entrando»).
    func add(urls: [URL], at point: CGPoint? = nil, move: Bool = false) {
        for url in urls {
            let target = unique(url.lastPathComponent)
            do {
                if move { try FileManager.default.moveItem(at: url, to: target) }
                else { try FileManager.default.copyItem(at: url, to: target) }
            } catch {
                NSLog("Nido: could not add \(url.path) to the canvas: \(error)")
                continue
            }
            let p = point.map { CGPoint(x: $0.x + Double(cascade % 3) * 24, y: $0.y + Double(cascade % 3) * 18) } ?? nextSpot()
            if point != nil { cascade += 1 }
            if Self.isImage(target), let image = NSImage(contentsOf: target) {
                let size = Self.fit(image.size, max: 190)
                items.append(CanvasItem(kind: .image, x: p.x, y: p.y, w: size.width, h: size.height,
                                        file: target.lastPathComponent, name: url.lastPathComponent, tilt: tilt()))
            } else {
                items.append(CanvasItem(kind: .file, x: p.x, y: p.y, w: 128, h: 150,
                                        file: target.lastPathComponent, name: url.lastPathComponent, tilt: tilt()))
            }
        }
        scheduleSave()
    }

    func addImage(data: Data, at point: CGPoint? = nil) {
        guard let rep = NSBitmapImageRep(data: data), let png = rep.representation(using: .png, properties: [:]) else { return }
        let target = unique("Imagen.png")
        try? png.write(to: target)
        add(existing: target, at: point)
    }

    /// A file already written into the day's folder.
    private func add(existing target: URL, at point: CGPoint?) {
        let p = point ?? nextSpot()
        if let image = NSImage(contentsOf: target) {
            let size = Self.fit(image.size, max: 190)
            items.append(CanvasItem(kind: .image, x: p.x, y: p.y, w: size.width, h: size.height,
                                    file: target.lastPathComponent, tilt: tilt()))
            scheduleSave()
        }
    }

    func addLink(_ link: URL, at point: CGPoint? = nil) {
        let p = point ?? nextSpot()
        items.append(CanvasItem(kind: .link, x: p.x, y: p.y, w: 200, h: 74, text: link.absoluteString, tilt: tilt()))
        scheduleSave()
    }

    func addText(_ text: String, at point: CGPoint? = nil) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        if let url = URL(string: t), url.scheme?.hasPrefix("http") == true, !t.contains(" ") {
            addLink(url, at: point)
        } else {
            addNote(at: point, text: t)
        }
    }

    /// Whatever is on the clipboard: files, a picture, a link or text.
    func paste() {
        let pb = NSPasteboard.general
        if let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty {
            add(urls: urls)
        } else if let data = pb.data(forType: .png) ?? pb.data(forType: .tiff) {
            addImage(data: data)
        } else if let s = pb.string(forType: .string) {
            addText(s)
        }
    }

    // MARK: Changing

    func update(_ id: UUID, _ change: (inout CanvasItem) -> Void) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        change(&items[i])
        scheduleSave()
    }

    func bringToFront(_ id: UUID) {
        guard let i = items.firstIndex(where: { $0.id == id }), i != items.count - 1 else { return }
        items.append(items.remove(at: i))
        scheduleSave()
    }

    /// Takes it off the canvas; its copy goes to the Trash, so nothing is lost for good.
    func remove(_ id: UUID) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        let item = items.remove(at: i)
        // To the Trash in the background, so the board never waits for the disk.
        if let url = url(of: item) {
            DispatchQueue.global(qos: .utility).async { try? FileManager.default.trashItem(at: url, resultingItemURL: nil) }
        }
        scheduleSave()
    }

    func clear() {
        let urls = items.compactMap(url(of:))
        DispatchQueue.global(qos: .utility).async {
            for url in urls { try? FileManager.default.trashItem(at: url, resultingItemURL: nil) }
        }
        items = []
        cascade = 0
        scheduleSave()
    }

    // MARK: Helpers

    private func unique(_ name: String) -> URL {
        try? FileManager.default.createDirectory(at: dayFolder, withIntermediateDirectories: true)
        let base = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension
        var url = dayFolder.appendingPathComponent(name)
        var n = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = dayFolder.appendingPathComponent(ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)")
            n += 1
        }
        return url
    }

    static func isImage(_ url: URL) -> Bool {
        ["png", "jpg", "jpeg", "heic", "gif", "tiff", "webp", "bmp"].contains(url.pathExtension.lowercased())
    }

    static func fit(_ size: CGSize, max m: Double) -> CGSize {
        guard size.width > 0, size.height > 0 else { return CGSize(width: m, height: m) }
        let s = m / Double(Swift.max(size.width, size.height))
        return CGSize(width: Double(size.width) * s, height: Double(size.height) * s)
    }
}

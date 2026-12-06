import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// What can arrive when something is dropped on the notch.
enum DroppedThing {
    case files([URL])
    case link(URL)
    case image(Data)
    case text(String)
}

/// Reads a drag pasteboard in the order that keeps the most: real files first, then files that
/// are still being written (the screenshot thumbnail, Mail and Photos send «promised» files),
/// then links, images and plain text.
enum DropReader {
    static let types: [NSPasteboard.PasteboardType] =
        [.fileURL, .URL, .tiff, .png, .string] + NSFilePromiseReceiver.readableDraggedTypes.map { NSPasteboard.PasteboardType($0) }

    static func read(_ pb: NSPasteboard, promisesInto folder: URL, done: @escaping ([DroppedThing]) -> Void) {
        if let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty {
            done([.files(urls)])
            return
        }
        if let promises = pb.readObjects(forClasses: [NSFilePromiseReceiver.self], options: nil) as? [NSFilePromiseReceiver],
           !promises.isEmpty {
            var received: [URL] = []
            let group = DispatchGroup()
            // One at a time, so the list of received files is never written from two threads.
            let queue = OperationQueue()
            queue.maxConcurrentOperationCount = 1
            for promise in promises {
                group.enter()
                promise.receivePromisedFiles(atDestination: folder, options: [:], operationQueue: queue) { url, error in
                    if error == nil { received.append(url) }
                    group.leave()
                }
            }
            group.notify(queue: .main) { done(received.isEmpty ? [] : [.files(received)]) }
            return
        }
        if let urls = pb.readObjects(forClasses: [NSURL.self], options: nil) as? [URL], let link = urls.first,
           link.scheme?.hasPrefix("http") == true {
            done([.link(link)])
            return
        }
        if let data = pb.data(forType: .png) ?? pb.data(forType: .tiff) {
            done([.image(data)])
            return
        }
        if let text = pb.string(forType: .string), !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            done([.text(text)])
            return
        }
        done([])
    }
}

/// An AppKit drop target behind the notch shape. AppKit (unlike SwiftUI's onDrop) can take
/// promised files, so a screenshot dragged straight from its thumbnail lands too.
struct DropCatcher: NSViewRepresentable {
    @Binding var targeted: Bool
    /// The drop has been let go and is being read.
    var onBegin: () -> Void = {}
    let onDrop: ([DroppedThing]) -> Void

    func makeNSView(context: Context) -> CatcherView {
        let v = CatcherView()
        v.registerForDraggedTypes(DropReader.types)
        v.onTarget = { targeted = $0 }
        v.onBegin = onBegin
        v.onDrop = onDrop
        return v
    }

    func updateNSView(_ v: CatcherView, context: Context) {
        v.onTarget = { targeted = $0 }
        v.onBegin = onBegin
        v.onDrop = onDrop
    }

    final class CatcherView: NSView {
        var onTarget: (Bool) -> Void = { _ in }
        var onBegin: () -> Void = {}
        var onDrop: ([DroppedThing]) -> Void = { _ in }

        /// Copy if the source allows it, otherwise whatever it does allow (some sources, like
        /// Finder or a browser's downloads, may not offer a plain copy).
        private func operation(_ sender: NSDraggingInfo) -> NSDragOperation {
            let mask = sender.draggingSourceOperationMask
            for op in [NSDragOperation.copy, .generic, .link, .move, .every] where mask.contains(op) { return op }
            return .copy
        }

        override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
            onTarget(true)
            let types = sender.draggingPasteboard.types?.map(\.rawValue).prefix(6).joined(separator: ", ") ?? "—"
            Diag.log("Encima del nido (máscara \(sender.draggingSourceOperationMask.rawValue); \(types))")
            return operation(sender)
        }

        override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation { operation(sender) }

        override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool { true }

        override func draggingExited(_ sender: NSDraggingInfo?) {
            onTarget(false)
            Diag.log("Salió del nido sin soltar")
        }

        override func draggingEnded(_ sender: NSDraggingInfo) {
            onTarget(false)
            Diag.log("Arrastre terminado en \(Int(sender.draggingLocation.x)),\(Int(sender.draggingLocation.y)) de la ventana")
        }

        override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
            onTarget(false)
            onBegin()
            Diag.log("Soltando…")
            let drop = onDrop
            DropReader.read(sender.draggingPasteboard, promisesInto: NidoStore.incomingFolder) { things in
                if things.isEmpty { Diag.log("Soltado, pero no supe leer lo que traía") }
                else { drop(things) }
            }
            return true
        }
    }
}

/// The invisible window over the notch and its wings (see `NotchController.placeSensor`).
final class DropSensorPanel: NSPanel {
    init(onArrive: @escaping () -> Void, onBegin: @escaping () -> Void, onDrop: @escaping ([DroppedThing]) -> Void) {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        // Not fully clear, and set on purpose: a window that draws nothing lets the mouse fall through.
        backgroundColor = NSColor.black.withAlphaComponent(0.02)
        ignoresMouseEvents = false
        hasShadow = false
        isMovable = false
        hidesOnDeactivate = false
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 3)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        let view = SensorView()
        view.onArrive = onArrive
        view.onBegin = onBegin
        view.onDrop = onDrop
        view.registerForDraggedTypes(DropReader.types)
        contentView = view
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    final class SensorView: NSView {
        var onArrive: () -> Void = {}
        var onBegin: () -> Void = {}
        var onDrop: ([DroppedThing]) -> Void = { _ in }

        override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
            Diag.log("Algo llega al notch arrastrado (máscara \(sender.draggingSourceOperationMask.rawValue))")
            onArrive()
            return .copy
        }
        override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation { .copy }
        override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool { true }
        override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
            Diag.log("Soltado sobre el notch")
            onBegin()
            let drop = onDrop
            DropReader.read(sender.draggingPasteboard, promisesInto: NidoStore.incomingFolder) { things in
                if !things.isEmpty { drop(things) }
            }
            return true
        }
    }
}

import UniformTypeIdentifiers
import AppKit
import Combine

/// Notices AirDrops arriving in Descargas. macOS has no public «AirDrop incoming» API, so it uses two
/// public signals: the progress macOS publishes for a file being received (what Finder draws as the bar
/// on the icon), and new files in Descargas whose quarantine tag says they came through `sharingd`
/// (AirDrop's process). If the first never comes, the second still shows «recibido».
final class AirDropWatcher: ObservableObject {
    enum State: Equatable {
        case idle
        case receiving(fraction: Double, count: Int)
        case received(urls: [URL])
    }

    @Published private(set) var state: State = .idle

    private let downloads = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads")
    private var subscriber: Any?
    private var watched: [ObjectIdentifier: (Progress, NSKeyValueObservation)] = [:]
    private var source: DispatchSourceFileSystemObject?
    private var known = Set<String>()
    private var pending: [URL] = []
    private var flush: DispatchWorkItem?
    private var clear: DispatchWorkItem?

    func start() {
        known = Set((try? FileManager.default.contentsOfDirectory(atPath: downloads.path)) ?? [])
        // 1. Progress of files being received into Descargas.
        subscriber = Progress.addSubscriber(forFileURL: downloads) { [weak self] progress in
            guard let self else { return nil }
            let kind = progress.userInfo[.fileOperationKindKey] as? Progress.FileOperationKind
            // Only receiving (AirDrop); downloads from the browser and copies are left alone.
            guard kind == .receiving else { return nil }
            DispatchQueue.main.async { self.track(progress) }
            return { [weak self] in DispatchQueue.main.async { self?.untrack(progress) } }
        }
        // 2. New files in Descargas.
        let fd = open(downloads.path, O_EVTONLY)
        guard fd >= 0 else { Diag.log("AirDrop: no puedo vigilar Descargas"); return }
        let src = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: .write, queue: .main)
        src.setEventHandler { [weak self] in self?.scan() }
        src.setCancelHandler { close(fd) }
        src.resume()
        source = src
        Diag.log("AirDrop: vigilando Descargas")
    }

    /// Clicking the notch: one file opens, several are shown in Finder. An app, a script or an
    /// installer is only shown, never opened: running it is for you to decide in Finder.
    func openReceived() {
        guard case .received(let urls) = state else { return }
        if urls.count == 1, !Self.runsCode(urls[0]) { NSWorkspace.shared.open(urls[0]) }
        else { NSWorkspace.shared.activateFileViewerSelecting(urls) }
        dismiss()
    }

    static func runsCode(_ url: URL) -> Bool {
        let type = (try? url.resourceValues(forKeys: [.contentTypeKey]))?.contentType
            ?? UTType(filenameExtension: url.pathExtension)
        let risky: [UTType] = [.application, .applicationBundle, .executable, .script, .shellScript,
                               .unixExecutable, .package, .bundle, .pluginBundle]
        if let type, risky.contains(where: { type.conforms(to: $0) }) { return true }
        let ext = url.pathExtension.lowercased()
        return ["app", "command", "tool", "sh", "zsh", "pkg", "mpkg", "terminal", "workflow",
                "scpt", "scptd", "applescript", "jar", "py", "rb", "pl"].contains(ext)
    }

    func dismiss() {
        clear?.cancel()
        state = .idle
    }

    // MARK: Progress

    private func track(_ p: Progress) {
        let id = ObjectIdentifier(p)
        let obs = p.observe(\.fractionCompleted, options: [.initial, .new]) { [weak self] _, _ in
            DispatchQueue.main.async { self?.updateReceiving() }
        }
        watched[id] = (p, obs)
        Diag.log("AirDrop: recibiendo \(p.fileURL?.lastPathComponent ?? "algo")")
        updateReceiving()
    }

    private func untrack(_ p: Progress) {
        watched[ObjectIdentifier(p)] = nil
        if watched.isEmpty, case .receiving = state {
            // Finished: the file itself shows up in Descargas; scan() turns it into «recibido».
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.scan() }
            // Cancelled or declined: nothing arrives, so let go after a few seconds.
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
                guard let self, self.watched.isEmpty, case .receiving = self.state else { return }
                Diag.log("AirDrop: no llegó nada")
                self.state = .idle
            }
        } else {
            updateReceiving()
        }
    }

    private func updateReceiving() {
        guard !watched.isEmpty else { return }
        let all = watched.values.map(\.0)
        let fraction = all.map(\.fractionCompleted).reduce(0, +) / Double(all.count)
        let count = all.map { $0.fileTotalCount ?? 1 }.reduce(0, +)
        clear?.cancel()
        state = .receiving(fraction: min(1, max(0, fraction)), count: max(1, count))
    }

    // MARK: New files

    private func scan() {
        let now = Set((try? FileManager.default.contentsOfDirectory(atPath: downloads.path)) ?? [])
        let added = now.subtracting(known)
        known = now
        for name in added where !name.hasPrefix(".") {
            let url = downloads.appendingPathComponent(name)
            // Still being written by AirDrop? Its progress will finish first.
            if Self.isFromAirDrop(url) { pending.append(url) }
        }
        guard !pending.isEmpty else { return }
        // Several files of one AirDrop land within a moment: wait a little and show them together.
        flush?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.showReceived() }
        flush = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: work)
    }

    private func showReceived() {
        guard !pending.isEmpty, watched.isEmpty else { return }
        let urls = pending
        pending = []
        Diag.log("AirDrop: recibido \(urls.count) · \(urls.map(\.lastPathComponent).joined(separator: ", "))")
        state = .received(urls: urls)
        let work = DispatchWorkItem { [weak self] in
            if case .received = self?.state { self?.state = .idle }
        }
        clear = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 6, execute: work)
    }

    /// AirDrop marks what it brings with a quarantine tag from its process, `sharingd`.
    static func isFromAirDrop(_ url: URL) -> Bool {
        let name = "com.apple.quarantine"
        let size = getxattr(url.path, name, nil, 0, 0, 0)
        guard size > 0 else { return false }
        var data = Data(count: size)
        let read = data.withUnsafeMutableBytes { getxattr(url.path, name, $0.baseAddress, size, 0, 0) }
        guard read > 0, let tag = String(data: data.prefix(read), encoding: .utf8) else { return false }
        return tag.localizedCaseInsensitiveContains("sharingd") || tag.localizedCaseInsensitiveContains("AirDrop")
    }
}

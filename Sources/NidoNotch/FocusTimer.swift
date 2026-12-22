import AppKit
import Foundation

/// The 25-minute focus timer shown in the Foco card and beside the closed notch.
final class FocusTimer: ObservableObject {
    enum State { case ready, running, paused, finished }

    @Published private(set) var state: State = .ready
    @Published private(set) var remaining: TimeInterval = 25 * 60
    @Published var length: TimeInterval = 25 * 60
    @Published var taskTitle: String? = nil

    private var endDate: Date?
    private var ticker: Timer?

    var progress: Double { length > 0 ? min(1, max(0, 1 - remaining / length)) : 0 }

    var label: String {
        let total = Int(remaining.rounded(.up))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    var statusLabel: String {
        switch state {
        case .ready: return "Listo"
        case .running: return "En marcha"
        case .paused: return "En pausa"
        case .finished: return "Hecho"
        }
    }

    var isActive: Bool { state == .running || state == .paused }

    func start() {
        if state == .finished || state == .ready { remaining = length }
        endDate = Date().addingTimeInterval(remaining)
        state = .running
        ticker?.invalidate()
        ticker = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(ticker!, forMode: .common)
    }

    func pause() {
        guard state == .running else { return }
        tick()
        // If the deadline just passed, keep the completed state rather than pausing at zero.
        guard state == .running else { return }
        ticker?.invalidate()
        ticker = nil
        endDate = nil
        state = .paused
    }

    func toggle() { state == .running ? pause() : start() }

    /// «+5 min»: five more minutes on this session only (the usual length stays). After it has
    /// finished, it starts again with five minutes.
    func addFive() {
        if state == .finished {
            remaining = 5 * 60
            endDate = Date().addingTimeInterval(remaining)
            state = .running
            ticker?.invalidate()
            ticker = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in self?.tick() }
            RunLoop.main.add(ticker!, forMode: .common)
            return
        }
        remaining += 5 * 60
        if state == .running { endDate = endDate?.addingTimeInterval(5 * 60) }
    }

    /// Changes how long the focus lasts. A running timer keeps going; otherwise it is ready with the new time.
    func setLength(minutes: Int) {
        length = TimeInterval(minutes * 60)
        if state != .running {
            reset()
        }
    }

    func finish() {
        ticker?.invalidate()
        ticker = nil
        endDate = nil
        state = .finished
        remaining = 0
    }

    func reset() {
        ticker?.invalidate()
        ticker = nil
        endDate = nil
        state = .ready
        remaining = length
    }

    /// End this session without a completion sound; a new start uses the chosen duration.
    func stop() {
        reset()
        taskTitle = nil
    }

    private func tick() {
        guard state == .running, let endDate else { return }
        remaining = max(0, endDate.timeIntervalSinceNow)
        if remaining <= 0 {
            finish()
            if UserDefaults.standard.object(forKey: "nido.focus.sound") as? Bool ?? true { NSSound(named: "Glass")?.play() }
        }
    }
}

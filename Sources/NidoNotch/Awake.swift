import Foundation
import IOKit.pwr_mgt

/// Keeps the Mac (and its screen) from sleeping, like `caffeinate -d`.
/// While it is on, the bird keeps its eyes open.
final class AwakeManager: ObservableObject {
    @Published private(set) var isOn = false
    @Published private(set) var until: Date? = nil

    private var assertion: IOPMAssertionID = 0
    private var timer: Timer?

    /// - Parameter duration: seconds, or nil to stay awake until turned off.
    func turnOn(for duration: TimeInterval?) {
        if !isOn {
            let reason = "Nido: mantener el Mac despierto" as CFString
            // «Mantener la pantalla encendida» on: the screen stays on; off: only the Mac stays awake.
            let keepScreen = UserDefaults.standard.object(forKey: "nido.awake.screen") as? Bool ?? true
            let type = keepScreen ? kIOPMAssertionTypePreventUserIdleDisplaySleep : kIOPMAssertionTypePreventUserIdleSystemSleep
            let result = IOPMAssertionCreateWithName(
                type as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                reason,
                &assertion)
            guard result == kIOReturnSuccess else { return }
            isOn = true
        }
        timer?.invalidate()
        if let duration {
            until = Date().addingTimeInterval(duration)
            timer = Timer.scheduledTimer(withTimeInterval: duration, repeats: false) { [weak self] _ in
                self?.turnOff()
            }
        } else {
            until = nil
        }
    }

    func turnOff() {
        timer?.invalidate()
        timer = nil
        if isOn {
            IOPMAssertionRelease(assertion)
            isOn = false
        }
        until = nil
    }

    func toggle() {
        isOn ? turnOff() : turnOn(for: 2 * 60 * 60)
    }

    /// «1:54»: hours and minutes left, for the notch's right wing.
    var clockLabel: String {
        guard let until else { return "" }
        let minutes = max(0, Int((until.timeIntervalSinceNow / 60).rounded(.up)))
        return String(format: "%d:%02d", minutes / 60, minutes % 60)
    }

    /// "2 h", "45 min" or "∞" for the pill.
    var remainingLabel: String {
        guard isOn else { return "" }
        guard let until else { return "∞" }
        let minutes = max(0, Int((until.timeIntervalSinceNow / 60).rounded(.up)))
        guard minutes >= 60 else { return "\(minutes) min" }
        let h = minutes / 60, m = minutes % 60
        return m == 0 ? "\(h) h" : "\(h) h \(m)"
    }
}

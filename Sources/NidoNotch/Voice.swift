import AVFoundation
import Foundation
import Speech

/// Voice notes: listens, writes down what you say (always on the Mac: the audio never leaves it),
/// and hands the text to the nest, which files it like anything else.
final class VoiceNotes: ObservableObject {
    enum State: Equatable { case idle, listening, saving, denied }

    @Published private(set) var state: State = .idle
    @Published private(set) var transcript = ""
    /// 0…1, how loud you are right now; the orb breathes with it.
    @Published private(set) var level: CGFloat = 0
    /// Shown under the orb when something went wrong.
    @Published var lastMessage: String? = nil

    var onFinished: (String) -> Void = { _ in }
    /// Where the recording was started: the Hoy card's mic makes a task; the orb, a note.
    enum Source { case orb, tasks }
    var source: Source = .orb

    private lazy var engine = AVAudioEngine()
    private lazy var recognizer = SFSpeechRecognizer(locale: Locale(identifier: "es-ES"))
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    /// Each recording has its own number, so a late reply from an earlier one never ends it.
    private var session = 0
    /// Asking for permission: a second click does not start a second recording.
    private var starting = false

    func toggle(from source: Source = .orb) {
        if state == .listening { stop() } else { self.source = source; start() }
    }

    func start() {
        guard !DesignPreview.isActive else { return }
        guard state != .listening, state != .saving, !starting else { return }
        starting = true
        SFSpeechRecognizer.requestAuthorization { status in
            AVCaptureDevice.requestAccess(for: .audio) { mic in
                DispatchQueue.main.async {
                    self.starting = false
                    guard status == .authorized, mic else { self.state = .denied; return }
                    self.begin()
                }
            }
        }
    }

    private func begin() {
        guard let recognizer, recognizer.isAvailable else { state = .denied; return }
        // Only on the Mac. Without the Spanish dictation model installed, macOS would send the
        // audio to Apple's servers, so Nido does not listen and says how to get the model.
        guard recognizer.supportsOnDeviceRecognition else {
            lastMessage = "Para dictar sin enviar nada fuera del Mac, activa Dictado en español en Ajustes del Sistema › Teclado y vuelve a probar."
            state = .idle
            return
        }
        transcript = ""
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = true
        request.addsPunctuation = true
        self.request = request

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        // No microphone (a Mac mini without one, say): say so instead of crashing.
        guard format.sampleRate > 0, format.channelCount > 0 else {
            lastMessage = "No encuentro ningún micrófono."
            state = .idle
            return
        }
        session += 1
        let mine = session
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            request.append(buffer)
            self?.measure(buffer)
        }
        engine.prepare()
        do { try engine.start() } catch { state = .idle; return }
        state = .listening

        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }
            if let result {
                let text = result.bestTranscription.formattedString
                // The recogniser can end with an empty «final» result; never let it wipe what you said.
                if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    DispatchQueue.main.async { self.transcript = text }
                }
            }
            if error != nil || (result?.isFinal ?? false) {
                DispatchQueue.main.async { if self.session == mine { self.finish() } }
            }
        }
    }

    func stop() {
        guard !DesignPreview.isActive else { return }
        guard state == .listening else { return }
        state = .saving
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        // If the recogniser takes too long, save what we have (this recording only).
        let mine = session
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            guard let self, self.session == mine else { return }
            self.finish()
        }
    }

    /// Esc: stop listening and keep nothing.
    func cancel() {
        guard !DesignPreview.isActive else { return }
        guard state == .listening else { return }
        transcript = ""
        finish(cancelled: true)
    }

    private func finish(cancelled: Bool = false) {
        guard state == .listening || state == .saving else { return }
        if engine.isRunning { engine.stop(); engine.inputNode.removeTap(onBus: 0) }
        task?.cancel()
        task = nil
        request = nil
        level = 0
        let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        state = .idle
        NSLog("Nido voz: terminado, %d caracteres", text.count)
        if cancelled { lastMessage = nil }
        else if text.isEmpty { lastMessage = "No te he oído. Prueba otra vez." } else { lastMessage = nil; onFinished(text) }
    }

    private func measure(_ buffer: AVAudioPCMBuffer) {
        guard let data = buffer.floatChannelData?[0] else { return }
        let n = Int(buffer.frameLength)
        var sum: Float = 0
        for i in 0..<n { sum += data[i] * data[i] }
        let rms = sqrt(sum / Float(max(n, 1)))
        let value = CGFloat(min(1, rms * 12))
        DispatchQueue.main.async { self.level = self.level * 0.6 + value * 0.4 }
    }

    /// Fixture state only; it never creates an audio engine or speech recognizer.
    func configureDesignPreview(state: State, transcript: String = "", level: CGFloat = 0) {
        guard DesignPreview.isActive else { return }
        self.state = state
        self.transcript = transcript
        self.level = level
    }
}

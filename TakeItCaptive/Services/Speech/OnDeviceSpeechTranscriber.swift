import Foundation
import Speech
import AVFoundation
import CaptiveCore

/// Dictation for the Home text field. Apple Speech, on device whenever the
/// device supports it, fed live from `AVAudioEngine`.
///
/// Audio never touches disk: microphone buffers go straight into the
/// recognition request and are dropped. (SpeakLife's dictation records to a
/// temporary WAV file first; that file is exactly what this app must not make,
/// so this port streams buffers instead.)
///
/// TODO(speech): SpeakLife moved off `installTap` after an uncatchable
/// AVFAudio exception (`CreateRecordingTap`) on some devices. The guard on the
/// input format below covers the known cause (a zero sample rate or channel
/// count while the route is changing). Watch Organizer crash reports for it.
/// TODO(speech): on iOS 26, consider `SpeechAnalyzer` / `SpeechTranscriber`.
@MainActor
final class OnDeviceSpeechTranscriber: SpeechTranscribing {

    enum TranscriberError: Error {
        case recognizerUnavailable
        case noAudioInput
    }

    private let recognizer: SFSpeechRecognizer?
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var onPartial: ((String) -> Void)?
    private var transcript = ""
    private var tapInstalled = false
    /// Results from a recognition that was already stopped are ignored.
    private var sessionID = UUID()

    /// - Parameter locale: nil follows the app's language (spec,
    ///   "Localization"): English listens in the phone's English locale,
    ///   then en-US; Spanish in es-US, then es-MX.
    init(locale: Locale? = nil) {
        let candidates: [Locale]
        if let locale {
            candidates = [locale, Locale(identifier: "en-US")]
        } else {
            switch AppLanguage.current() {
            case .es:
                candidates = [Locale(identifier: "es-US"), Locale(identifier: "es-MX"), Locale(identifier: "en-US")]
            case .en:
                candidates = [.current, Locale(identifier: "en-US")]
            }
        }
        self.recognizer = candidates.lazy.compactMap { SFSpeechRecognizer(locale: $0) }.first
    }

    var isAvailable: Bool {
        recognizer?.isAvailable ?? false
    }

    // MARK: - Permission

    func requestAuthorization() async -> Bool {
        let speechGranted = await Self.requestSpeechPermission()
        guard speechGranted else { return false }
        return await Self.requestMicrophonePermission()
    }

    nonisolated private static func requestSpeechPermission() async -> Bool {
        await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    nonisolated private static func requestMicrophonePermission() async -> Bool {
        await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            AVAudioApplication.requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }

    // MARK: - Listening

    func start(onPartial: @escaping (String) -> Void) throws {
        teardown()

        guard let recognizer, recognizer.isAvailable else {
            throw TranscriberError.recognizerUnavailable
        }

        let audioSession = AVAudioSession.sharedInstance()
        try audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
        try audioSession.setActive(true, options: .notifyOthersOnDeactivation)

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.taskHint = .dictation
        request.addsPunctuation = true
        // On device whenever the device can, so the thought never leaves it.
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }

        let input = audioEngine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            try? audioSession.setActive(false, options: .notifyOthersOnDeactivation)
            throw TranscriberError.noAudioInput
        }

        input.installTap(onBus: 0, bufferSize: 1024, format: format, block: Self.makeTap(for: request))
        tapInstalled = true

        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            teardown()
            throw error
        }

        self.transcript = ""
        self.onPartial = onPartial
        self.request = request
        let session = UUID()
        self.sessionID = session

        let handler = Self.makeResultHandler { [weak self] text, isDone in
            let owner = self
            Task { @MainActor in
                owner?.receive(text: text, isDone: isDone, session: session)
            }
        }
        self.task = recognizer.recognitionTask(with: request, resultHandler: handler)
    }

    func stop() -> String {
        let heard = transcript
        teardown()
        return heard
    }

    // MARK: - Private

    private func receive(text: String?, isDone: Bool, session: UUID) {
        guard session == sessionID, request != nil else { return }
        if let text {
            transcript = text
            onPartial?(text)
        }
        if isDone {
            // The recognizer finished on its own (silence limit or an error).
            // Give the microphone back; `stop()` still returns what was heard.
            // TODO(speech): tell the Home view model so its mic button resets
            // without a tap (needs a protocol addition).
            stopAudio()
        }
    }

    private func stopAudio() {
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        if tapInstalled {
            audioEngine.inputNode.removeTap(onBus: 0)
            tapInstalled = false
        }
        request?.endAudio()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func teardown() {
        stopAudio()
        task?.cancel()
        task = nil
        request = nil
        onPartial = nil
        sessionID = UUID()
    }

    /// Built outside the main actor: the tap runs on the audio thread.
    nonisolated private static func makeTap(for request: SFSpeechAudioBufferRecognitionRequest) -> AVAudioNodeTapBlock {
        return { buffer, _ in
            request.append(buffer)
        }
    }

    /// Built outside the main actor: results arrive on a background queue.
    nonisolated private static func makeResultHandler(
        _ deliver: @escaping @Sendable (String?, Bool) -> Void
    ) -> @Sendable (SFSpeechRecognitionResult?, Error?) -> Void {
        return { result, error in
            let text = result?.bestTranscription.formattedString
            let isDone = error != nil || (result?.isFinal ?? false)
            deliver(text, isDone)
        }
    }
}

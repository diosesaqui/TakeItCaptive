import Foundation
import Speech
import AVFoundation
import Accelerate
import CaptiveCore

/// Listens while the player holds the storm mic: on-device speech
/// recognition for the declaration, and the mic's level for how strongly it
/// was spoken ("loudness = authority").
///
/// Audio never touches disk: input buffers go straight into the recognition
/// request and are dropped. The same input tap measures each buffer's RMS
/// level in dBFS on the audio thread and hands only that number to the main
/// actor. The level is averaged over the hold, ignoring silence below
/// `silenceFloorDB` (the leading pause before the first word, and the gaps
/// between words), so the average is how loud the player spoke.
///
/// The round's audio session is set once for the whole round
/// (`activateSession`): `.playAndRecord` with the speaker as the default
/// route and Bluetooth hands-free allowed, so thunder can play right after
/// a strike without the session being reconfigured; `.ambient` when speech
/// is not available.
///
/// TODO(speech): test `SpeechAnalyzer` / `SpeechTranscriber` (iOS 26) against
/// `SFSpeechRecognizer` with `requiresOnDeviceRecognition` for latency and
/// accuracy on a real iPhone (spec, "Speech"), and ship the better one.
/// TODO(speech): `installTap` can raise an uncatchable AVFAudio exception
/// when the input format is invalid during a route change; the zero sample
/// rate / channel count guard below is the known fix (same as
/// OnDeviceSpeechTranscriber). Watch Organizer crash reports.
/// TODO(calibrate): `.measurement` mode turns off automatic gain control so
/// the level is honest; check the bands in `LoudnessBand.Calibration` on a
/// real iPhone with this mode.
@MainActor
final class StormListener: ObservableObject {

    enum Availability: Equatable {
        case unknown
        case ready
        /// Speech recognition or the microphone was not allowed.
        case denied
        /// No recognizer for this language, or it is offline.
        case unavailable
    }

    /// What one hold heard.
    struct Attempt {
        let transcript: String
        /// Average dBFS over the spoken part of the hold; -160 when nothing
        /// rose above the silence floor.
        let averageDB: Float
    }

    /// Buffers quieter than this are silence, left out of the average.
    static let silenceFloorDB: Float = -50

    @Published private(set) var availability: Availability = .unknown
    /// The live partial transcript while holding.
    @Published private(set) var partial: String = ""
    /// The live level, 0 (silence) to 1 (very loud), for the mic ring.
    @Published private(set) var level: Double = 0
    @Published private(set) var isListening = false

    private let recognizer: SFSpeechRecognizer?
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var tapInstalled = false
    /// Results and levels from an attempt that was already finished are ignored.
    private var sessionID = UUID()
    private var transcript = ""
    private var gotFinal = false
    private var levelSum: Double = 0
    private var levelCount = 0
    private var sessionActive = false

    /// - Parameter language: the storm's language. English listens in the
    ///   phone's English locale, then en-US; Spanish in es-US, then es-MX
    ///   (the same choice as OnDeviceSpeechTranscriber).
    init(language: AppLanguage = AppLanguage.current()) {
        let candidates: [Locale]
        switch language {
        case .es:
            candidates = [Locale(identifier: "es-US"), Locale(identifier: "es-MX"), Locale(identifier: "en-US")]
        case .en:
            let current = Locale.current
            let isEnglish = current.identifier.lowercased().hasPrefix("en")
            candidates = isEnglish ? [current, Locale(identifier: "en-US")] : [Locale(identifier: "en-US")]
        }
        self.recognizer = candidates.lazy.compactMap { SFSpeechRecognizer(locale: $0) }.first
    }

    // MARK: - Permission

    /// Asks for speech recognition and the microphone (once; later calls
    /// answer at once). True when the mic can be used this round.
    func prepare() async -> Bool {
        guard recognizer != nil else {
            availability = .unavailable
            return false
        }
        let speechGranted = await Self.requestSpeechPermission()
        guard speechGranted else {
            availability = .denied
            return false
        }
        let micGranted = await Self.requestMicrophonePermission()
        guard micGranted else {
            availability = .denied
            return false
        }
        guard let recognizer, recognizer.isAvailable else {
            availability = .unavailable
            return false
        }
        availability = .ready
        return true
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

    // MARK: - Session

    /// Sets the audio session for the whole round.
    func activateSession(recording: Bool) {
        let session = AVAudioSession.sharedInstance()
        do {
            if recording {
                try session.setCategory(.playAndRecord, mode: .measurement,
                                        options: [.defaultToSpeaker, .allowBluetoothHFP])
                // Strikes land right after the mic stops; keep their haptics.
                try? session.setAllowHapticsAndSystemSoundsDuringRecording(true)
            } else {
                try session.setCategory(.ambient, mode: .default, options: [])
            }
            try session.setActive(true)
            sessionActive = true
        } catch {
            sessionActive = false
        }
    }

    /// Stops listening and gives the audio back to other apps.
    func deactivateSession() {
        cancel()
        guard sessionActive else { return }
        sessionActive = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // MARK: - One hold

    /// Starts listening for one declaration. False when the mic cannot be used.
    func begin(expecting declaration: String) -> Bool {
        cancel()
        guard availability == .ready, let recognizer, recognizer.isAvailable else { return false }
        if !sessionActive {
            activateSession(recording: true)
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.taskHint = .dictation
        request.contextualStrings = [declaration]
        // On device whenever the device can: no audio leaves the phone.
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }

        let input = audioEngine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else { return false }

        let session = UUID()
        sessionID = session
        transcript = ""
        partial = ""
        gotFinal = false
        levelSum = 0
        levelCount = 0
        level = 0

        let levelSink: @Sendable (Float) -> Void = { [weak self] decibels in
            let owner = self
            Task { @MainActor in
                owner?.receive(level: decibels, session: session)
            }
        }
        input.installTap(onBus: 0, bufferSize: 1024, format: format,
                         block: Self.makeTap(for: request, level: levelSink))
        tapInstalled = true

        audioEngine.prepare()
        do {
            try audioEngine.start()
        } catch {
            stopAudioInput()
            sessionID = UUID()
            return false
        }

        self.request = request
        let handler = Self.makeResultHandler { [weak self] text, isDone in
            let owner = self
            Task { @MainActor in
                owner?.receive(text: text, isDone: isDone, session: session)
            }
        }
        task = recognizer.recognitionTask(with: request, resultHandler: handler)
        isListening = true
        return true
    }

    /// The player let go: the mic stops at once and the recognizer gets the
    /// end of the audio. Returns what was heard so far and the hold's level.
    /// Call `awaitFinal` (or `cancel`) after.
    func endAudio() -> Attempt {
        stopAudioInput()
        isListening = false
        level = 0
        let average: Float = levelCount > 0 ? Float(levelSum / Double(levelCount)) : -160
        return Attempt(transcript: transcript, averageDB: average)
    }

    /// Waits for the recognizer's final result, at most `timeout` seconds,
    /// or until `isEnough` accepts what was heard. Then finishes the attempt
    /// and returns the best transcript.
    func awaitFinal(timeout: TimeInterval, until isEnough: (String) -> Bool) async -> String {
        let deadline = Date().addingTimeInterval(timeout)
        while !gotFinal, task != nil, Date() < deadline, !isEnough(transcript) {
            try? await Task.sleep(nanoseconds: 30_000_000)
        }
        let heard = transcript
        finishRecognition()
        return heard
    }

    /// Drops the attempt in progress, if any.
    func cancel() {
        stopAudioInput()
        finishRecognition()
        isListening = false
        partial = ""
        level = 0
    }

    // MARK: - Private

    private func receive(level decibels: Float, session: UUID) {
        guard session == sessionID, isListening else { return }
        level = min(max(Double(decibels + 60) / 50, 0), 1)
        guard decibels >= Self.silenceFloorDB else { return }
        levelSum += Double(decibels)
        levelCount += 1
    }

    private func receive(text: String?, isDone: Bool, session: UUID) {
        guard session == sessionID else { return }
        if let text {
            transcript = text
            partial = text
        }
        if isDone {
            gotFinal = true
            // The recognizer ended on its own (an error or its silence
            // limit): give the microphone back; the hold still reads what
            // was heard.
            if isListening {
                stopAudioInput()
            }
        }
    }

    private func stopAudioInput() {
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        if tapInstalled {
            audioEngine.inputNode.removeTap(onBus: 0)
            tapInstalled = false
        }
        request?.endAudio()
    }

    private func finishRecognition() {
        task?.cancel()
        task = nil
        request = nil
        sessionID = UUID()
    }

    /// Built outside the main actor: the tap runs on the audio thread. It
    /// feeds the recognizer and measures the buffer's level.
    nonisolated private static func makeTap(for request: SFSpeechAudioBufferRecognitionRequest,
                                            level: @escaping @Sendable (Float) -> Void) -> AVAudioNodeTapBlock {
        return { buffer, _ in
            request.append(buffer)
            level(StormListener.decibels(of: buffer))
        }
    }

    /// RMS of the first channel, in dBFS (0 is full scale), floored at -160.
    nonisolated private static func decibels(of buffer: AVAudioPCMBuffer) -> Float {
        guard let channels = buffer.floatChannelData, buffer.frameLength > 0 else { return -160 }
        var rms: Float = 0
        vDSP_rmsqv(channels[0], 1, &rms, vDSP_Length(buffer.frameLength))
        guard rms > 0 else { return -160 }
        return max(20 * log10f(rms), -160)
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

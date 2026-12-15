import Foundation
import Combine
import CaptiveCore

/// Home: the counter, the sky, the thought field, dictation and submit.
@MainActor
final class HomeViewModel: ObservableObject {

    @Published var text: String = ""
    @Published private(set) var totalSpoken: Int = 0
    /// True once the counter has been read at least once, so Home never
    /// flashes its first-launch line before the real total arrives.
    @Published private(set) var hasLoadedCounter = false
    @Published private(set) var isSubmitting = false
    @Published private(set) var isListening = false
    /// A short, plain line shown under the field (dictation problems).
    @Published var notice: String?
    /// Claude's calm message when it will not write for a thought (for
    /// example words against another person). Shown under the field in place
    /// of an answer; there is no fallback answer for a decline.
    @Published private(set) var declinedMessage: String?
    /// Storm mode's sky behind the counter (spec: "the sky becomes the
    /// backdrop of Home"), worked out from `lastSpokenAt`.
    @Published private(set) var sky: SkyState
    /// Whole hours of clear sky left ("Clear for 14 hours"); nil unless clear.
    @Published private(set) var clearHoursLeft: Int?
    /// Quick Catch: caught thoughts waiting in the Inbox.
    @Published private(set) var caughtCount = 0
    /// The check-in Home offers now (morning until noon, evening from 5 PM,
    /// until it's done that day).
    @Published private(set) var suggestedCheckIn: CheckInSlot?

    private let capture: CaptureHandling
    private let safety: SafetyChecking
    private let storage: StorageService
    private let speech: SpeechTranscribing
    private let stormProgress: StormProgressStore

    /// True once dictation added words to the field, for `capture_submitted`.
    private var usedVoice = false
    /// Whatever was in the field before dictation started.
    private var textBeforeDictation = ""

    init(capture: CaptureHandling, safety: SafetyChecking, storage: StorageService, speech: SpeechTranscribing,
         stormProgress: StormProgressStore = .shared) {
        self.capture = capture
        self.safety = safety
        self.storage = storage
        self.speech = speech
        self.stormProgress = stormProgress
        let lastSpokenAt = stormProgress.progress.lastSpokenAt
        self.sky = StormSky.state(lastSpokenAt: lastSpokenAt)
        self.clearHoursLeft = StormSky.clearHoursLeft(lastSpokenAt: lastSpokenAt)
    }

    var canSubmit: Bool {
        !trimmedText.isEmpty && !isSubmitting
    }

    private var trimmedText: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Counter

    /// Every storm broken counts as a thought taken captive (spec, "How it
    /// fits"): storms that stored a thought are already in
    /// `storage.totalSpoken()`; library storms with no stored thought are
    /// added from `StormProgress.uncountedWins`.
    func refreshCounter() async {
        if let total = try? await storage.totalSpoken() {
            totalSpoken = total + max(0, stormProgress.progress.uncountedWins)
        }
        hasLoadedCounter = true
    }

    // MARK: - Quick Catch

    func refreshInbox() {
        let count = QuickCatchStore.shared.count
        if count != caughtCount { caughtCount = count }
        let slot = CheckInProgressStore.shared.suggestedSlot()
        if slot != suggestedCheckIn { suggestedCheckIn = slot }
    }

    // MARK: - Sky

    /// Rereads `lastSpokenAt` and works the sky out for now. Cheap; Home calls
    /// it on appear, on `.stormProgressDidChange`, when the app becomes
    /// active, and once a minute while it is on screen.
    func refreshSky(now: Date = Date()) {
        let lastSpokenAt = stormProgress.progress.lastSpokenAt
        let state = StormSky.state(lastSpokenAt: lastSpokenAt, now: now)
        let hours = StormSky.clearHoursLeft(lastSpokenAt: lastSpokenAt, now: now)
        if state != sky { sky = state }
        if hours != clearHoursLeft { clearHoursLeft = hours }
    }

    // MARK: - Dictation

    func toggleDictation() async {
        if isListening {
            stopDictation()
            return
        }

        notice = nil
        guard await speech.requestAuthorization() else {
            notice = String(localized: "Microphone or speech access is off. You can type your thought instead, or turn access on in Settings.")
            Haptics.warning()
            return
        }

        let base = trimmedText
        textBeforeDictation = base.isEmpty ? "" : base + " "
        do {
            try speech.start { [weak self] partial in
                guard let self else { return }
                self.text = self.textBeforeDictation + partial
                if !partial.isEmpty { self.usedVoice = true }
            }
            // The mic button's own press already gave the selection tick.
            isListening = true
        } catch {
            isListening = false
            notice = String(localized: "Dictation isn't available right now. You can type your thought instead.")
            Haptics.warning()
        }
    }

    func stopDictation() {
        guard isListening else { return }
        let heard = speech.stop()
        isListening = false
        if !heard.isEmpty {
            text = textBeforeDictation + heard
            usedVoice = true
        }
        // No haptic here: the mic button ticks on press, and submit's
        // GoldButton already fires confirm(); two on one moment is noise.
    }

    // MARK: - Submit

    /// What "Answer it" leads to.
    enum SubmitStep {
        /// Clear of the crisis check: sort it first ("Whose voice is this?").
        case sort(thought: String, inputMethod: InputMethod)
        /// The capture service's own outcome (here only for a crisis entry).
        case outcome(CaptureOutcome)
    }

    /// The crisis check runs on the phone first, so a crisis entry never
    /// reaches the sort screen; anything else goes to the sort, which sends
    /// it for its answer (and `CaptureService` checks safety again there).
    /// Returns nil when there was nothing to submit.
    func submitForSort() async -> SubmitStep? {
        stopDictation()
        let thought = trimmedText
        guard !thought.isEmpty, !isSubmitting else { return nil }
        notice = nil
        declinedMessage = nil
        if safety.assess(thought) == .crisis {
            guard let outcome = await submit() else { return nil }
            return .outcome(outcome)
        }
        let method: InputMethod = usedVoice ? .voice : .typed
        // Home is empty when they come back; the sort screen keeps the words.
        text = ""
        usedVoice = false
        return .sort(thought: thought, inputMethod: method)
    }

    /// Runs the thought through the capture service (safety first, inside the
    /// service). Returns nil when there was nothing to submit.
    func submit() async -> CaptureOutcome? {
        stopDictation()
        let thought = trimmedText
        guard !thought.isEmpty, !isSubmitting else { return nil }

        isSubmitting = true
        notice = nil
        declinedMessage = nil
        let method: InputMethod = usedVoice ? .voice : .typed
        let outcome = await capture.submit(thought: thought, inputMethod: method, isOnboarding: false)
        isSubmitting = false

        switch outcome {
        case .crisis, .answered:
            // Clear the field so Home is empty when they come back.
            text = ""
            usedVoice = false
        case .needsPaywall:
            // Keep their words so they can answer it after subscribing.
            break
        case .declined(let message):
            // Keep their words so they can say what is underneath it.
            declinedMessage = message
        }
        return outcome
    }

    /// Clears the declined message once they start rewording the thought.
    func textDidChange() {
        if declinedMessage != nil { declinedMessage = nil }
    }
}

import Foundation
import Combine
import CaptiveCore

/// Speak it, for a brand-new answer or a stored thought spoken again.
@MainActor
final class SpeakItViewModel: ObservableObject {

    enum Mode {
        /// First speaking of a new answer: stores the thought and counts it.
        case new(Answer)
        /// A stored thought, from History or a reminder tap.
        case again(UUID)
    }

    enum State: Equatable {
        case loading
        case ready
        case saving
        case missing
    }

    @Published private(set) var state: State = .loading
    /// Name it: spoken first, to the thing. Empty for a v1 thought.
    @Published private(set) var rebuke: String = ""
    /// Beat it: spoken second.
    @Published private(set) var declaration: String = ""
    /// Answer it: read, not counted. From the bundled Bible when the answer
    /// was written; as stored for a thought spoken again.
    @Published private(set) var verseText: String = ""
    /// "Isaías 26:3 · RV1909" (the reference alone on old thoughts).
    @Published private(set) var verseReference: String = ""
    @Published var errorMessage: String?
    /// "It came back" on a stored thought: how often it has returned.
    @Published private(set) var recurrence: RecurrenceSummary?
    /// True once "It came back" was tapped on this visit.
    @Published private(set) var markedCameBack = false

    private let mode: Mode
    private let capture: CaptureHandling
    private let storage: StorageService
    private let rescheduleReminders: () async -> Void
    /// One speaking per visit, however many times the mic is released.
    private var hasSpoken = false

    init(mode: Mode,
         capture: CaptureHandling,
         storage: StorageService,
         rescheduleReminders: @escaping () async -> Void) {
        self.mode = mode
        self.capture = capture
        self.storage = storage
        self.rescheduleReminders = rescheduleReminders

        if case .new(let answer) = mode {
            rebuke = answer.rebuke
            declaration = answer.declaration
            verseText = answer.verseText
            verseReference = AnswerParts.referenceLine(answer.referenceDisplay, translation: answer.translation)
            state = .ready
        }
    }

    func load() async {
        guard case .again(let id) = mode, state == .loading else { return }
        do {
            if let record = try await storage.thought(id: id) {
                rebuke = record.rebuke
                declaration = record.declaration
                verseText = record.verseText
                verseReference = AnswerParts.referenceLine(record.verseReference, translation: record.translation)
                recurrence = record.recurrence
                state = .ready
            } else {
                state = .missing
            }
        } catch {
            state = .missing
        }
    }

    /// Only a stored thought can come back (History, a reminder, a check-in).
    var canMarkCameBack: Bool {
        if case .again = mode { return state == .ready || state == .saving }
        return false
    }

    /// "It came back": one tap instead of typing the thought again. Once per
    /// visit.
    func markCameBack() async {
        guard case .again(let id) = mode, !markedCameBack else { return }
        markedCameBack = true
        do {
            let updated = try await capture.markCameBack(thoughtID: id)
            recurrence = updated.recurrence
        } catch {
            markedCameBack = false
            errorMessage = String(localized: "That didn't save. Please try again.")
        }
    }

    /// Both lines in the order they are spoken, for the mic's pacing.
    var spokenLines: String {
        SpokenAnswerParts.spokenLines(rebuke: rebuke, declaration: declaration)
    }

    /// Records the speaking. Returns the result to show on Captured, or nil
    /// when nothing was recorded (already spoken, or it failed).
    func speak(holdDurationMs: Int) async -> SpokenResult? {
        guard state == .ready, !hasSpoken else { return nil }
        hasSpoken = true
        state = .saving

        do {
            let result: SpokenResult
            switch mode {
            case .new(let answer):
                result = try await capture.completeCapture(answer, holdDurationMs: holdDurationMs, isOnboarding: false)
            case .again(let id):
                result = try await capture.speakAgain(thoughtID: id, holdDurationMs: holdDurationMs)
            }
            await rescheduleReminders()
            return result
        } catch {
            hasSpoken = false
            state = .ready
            errorMessage = String(localized: "We couldn't save that just now. Please try again.")
            return nil
        }
    }
}

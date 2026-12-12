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
    @Published private(set) var declaration: String = ""
    @Published private(set) var verseReference: String = ""
    @Published var errorMessage: String?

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
            declaration = answer.declaration
            verseReference = answer.pair.verseReference
            state = .ready
        }
    }

    func load() async {
        guard case .again(let id) = mode, state == .loading else { return }
        do {
            if let record = try await storage.thought(id: id) {
                declaration = record.declaration
                verseReference = record.verseReference
                state = .ready
            } else {
                state = .missing
            }
        } catch {
            state = .missing
        }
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
            errorMessage = "We couldn't save that just now. Please try again."
            return nil
        }
    }
}

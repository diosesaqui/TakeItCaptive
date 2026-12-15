import Foundation
import Combine
import CaptiveCore

/// "Whose voice is this?": a 5-second sort on a thought before its answer.
/// The thought already passed the on-device crisis check on Home, and
/// `CaptureService` checks it again first thing.
@MainActor
final class SortViewModel: ObservableObject {

    @Published private(set) var isSubmitting = false
    @Published private(set) var testsOpened = false
    @Published private(set) var chosen: VoiceVerdict?
    /// Claude's calm message when it will not write for the thought.
    @Published private(set) var declinedMessage: String?

    let thought: String
    private let inputMethod: InputMethod
    private let capture: CaptureHandling

    init(thought: String, inputMethod: InputMethod, capture: CaptureHandling) {
        self.thought = thought
        self.inputMethod = inputMethod
        self.capture = capture
    }

    func openTests() {
        testsOpened = true
    }

    /// Sends the thought with its verdict. Returns the outcome for the view
    /// to route, or nil when a submit is already running.
    func choose(_ verdict: VoiceVerdict) async -> CaptureOutcome? {
        guard !isSubmitting else { return nil }
        chosen = verdict
        isSubmitting = true
        declinedMessage = nil
        let outcome = await capture.submit(thought: thought, inputMethod: inputMethod, isOnboarding: false,
                                           sort: ThoughtSort(verdict: verdict, testsOpened: testsOpened))
        isSubmitting = false
        if case .declined(let message) = outcome {
            declinedMessage = message
        }
        if case .answered = outcome {} else { chosen = nil }
        return outcome
    }
}

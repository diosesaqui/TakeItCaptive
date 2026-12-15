import Foundation
import Combine
import CaptiveCore

/// "Whose voice is this?": a 5-second sort on a thought before its answer.
/// The thought already passed the on-device crisis check on Home, and
/// `CaptureService` checks it again first thing.
@MainActor
final class SortViewModel: ObservableObject {

    /// One of the three tests, one tap away under the choices. The verse is
    /// read from the bundled Bible in the app's language, never typed here.
    struct Test: Identifiable {
        let id: Int
        let question: String
        let verse: BundledVerse
    }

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

    /// Philippians 4:8, John 10:10, John 10:27.
    static var tests: [Test] {
        [
            Test(id: 1, question: String(localized: "Is it true by God's Word?"),
                 verse: BundledVerse(ScriptureRef.philippians4v8)),
            Test(id: 2, question: String(localized: "Does it steal, kill or destroy, or bring life?"),
                 verse: BundledVerse(ScriptureRef.john10v10)),
            Test(id: 3, question: String(localized: "Does it sound like the Shepherd?"),
                 verse: BundledVerse(ScriptureRef.john10v27)),
        ]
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

import XCTest
@testable import CaptiveCore

final class OnboardingResumeTests: XCTestCase {

    /// The 1.2 flow, in order.
    private let order = ["intro", "name", "topics", "hardest_time", "replay_length", "bad_news",
                         "why_romans_12_2", "your_turn", "good_news", "name_it", "beat_it",
                         "reminder", "paywall"]

    private func resume(_ step: String, hardestTime: String? = "night", replay: Int? = 3,
                        spoken: Bool = false, hasTopics: Bool = true) -> String? {
        let saved = OnboardingProgress(stepName: step, hardestTime: hardestTime,
                                       replayHours: replay, hasSpoken: spoken)
        return OnboardingResume.stepName(for: saved, order: order, hasTopics: hasTopics)
    }

    func testNothingSavedStartsAtTheIntro() {
        XCTAssertNil(OnboardingResume.stepName(for: nil, order: order, hasTopics: false))
    }

    func testIntroStartsAtTheIntro() {
        XCTAssertNil(resume("intro", hardestTime: nil, replay: nil, hasTopics: false))
    }

    func testUnknownStepStartsAtTheIntro() {
        XCTAssertNil(resume("spoke_to_storm"))
    }

    func testStoryStepsReopenWhereTheyLeft() {
        for step in ["name", "bad_news", "why_romans_12_2", "your_turn", "good_news", "name_it"] {
            XCTAssertEqual(resume(step), step, step)
        }
    }

    func testPaywallReopensAtThePaywall() {
        XCTAssertEqual(resume("paywall", spoken: true), "paywall")
    }

    func testReminderReopensAtTheReminder() {
        XCTAssertEqual(resume("reminder", spoken: true), "reminder")
    }

    func testBeatItWithoutSpeakingGoesBackToNameIt() {
        XCTAssertEqual(resume("beat_it"), "name_it")
    }

    func testOnceSpokenTheyNeverRepeatTheCapture() {
        XCTAssertEqual(resume("beat_it", spoken: true), "reminder")
        XCTAssertEqual(resume("name_it", spoken: true), "reminder")
    }

    func testMissingTopicsGoBackToTopics() {
        XCTAssertEqual(resume("good_news", hasTopics: false), "topics")
        XCTAssertEqual(resume("name", hasTopics: false), "name")
    }

    func testMissingHardestTimeGoesBackToThatQuestion() {
        XCTAssertEqual(resume("bad_news", hardestTime: nil), "hardest_time")
        XCTAssertEqual(resume("hardest_time", hardestTime: nil), "hardest_time")
    }

    func testMissingReplayGoesBackToThatQuestion() {
        XCTAssertEqual(resume("good_news", replay: nil), "replay_length")
        XCTAssertEqual(resume("replay_length", replay: nil), "replay_length")
    }

    func testProgressRoundTrips() throws {
        let saved = OnboardingProgress(stepName: "your_turn", hardestTime: "morning", replayHours: 8,
                                       hasSpoken: false, savedAt: Date(timeIntervalSince1970: 1_800_000_000))
        let data = try JSONEncoder().encode(saved)
        XCTAssertEqual(try JSONDecoder().decode(OnboardingProgress.self, from: data), saved)
    }
}

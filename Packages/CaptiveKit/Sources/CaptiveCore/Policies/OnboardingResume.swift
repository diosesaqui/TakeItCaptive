import Foundation

/// What onboarding remembers between launches, so closing the app partway
/// picks up where they left off instead of starting over at the intro.
///
/// Added Dec 2026: the step lived only in memory, and in 1.2 the people who
/// came back after closing the app partway quit on the first two screens,
/// some of them after already reaching the paywall.
///
/// Name, topics and hardest hour already live in `UserSettings`; this holds
/// only what does not.
public struct OnboardingProgress: Codable, Equatable, Sendable {
    /// The step's `step_name` (`onboarding_step_viewed`), which stays the
    /// same when steps are added or moved, unlike the step number.
    public var stepName: String
    /// `OnboardingViewModel.HardestTime` raw value, for the echo on the next screen.
    public var hardestTime: String?
    /// `OnboardingViewModel.Replay` hours, for the bad news and good news math.
    public var replayHours: Int?
    /// They spoke their first declaration, so the onboarding capture is saved.
    public var hasSpoken: Bool
    public var savedAt: Date

    public init(stepName: String, hardestTime: String? = nil, replayHours: Int? = nil,
                hasSpoken: Bool = false, savedAt: Date = Date()) {
        self.stepName = stepName
        self.hardestTime = hardestTime
        self.replayHours = replayHours
        self.hasSpoken = hasSpoken
        self.savedAt = savedAt
    }
}

public enum OnboardingResume {

    /// The step names the rules below lean on. They match
    /// `OnboardingViewModel.Step.analyticsName`.
    public enum StepName {
        public static let intro = "intro"
        public static let topics = "topics"
        public static let hardestTime = "hardest_time"
        public static let replay = "replay_length"
        public static let nameIt = "name_it"
        public static let beatIt = "beat_it"
        public static let reminder = "reminder"
    }

    /// The step to reopen at, or nil to start at the intro.
    ///
    /// - Parameters:
    ///   - saved: what the last launch saved, if anything.
    ///   - order: every step name in flow order.
    ///   - hasTopics: `UserSettings.topics` is not empty.
    ///
    /// Rules:
    /// - Nothing saved, the intro, or a step this build doesn't know: the intro.
    /// - Once they have spoken, everything up to Beat it is done: the reminder screen.
    /// - Beat it without having spoken: Name it. The answer to their thought
    ///   lived only in memory, so they ask again (the onboarding answer is free).
    /// - A later step whose earlier answer is missing goes back to that question,
    ///   so no screen echoes an answer they never gave.
    public static func stepName(for saved: OnboardingProgress?, order: [String], hasTopics: Bool) -> String? {
        guard let saved, let index = order.firstIndex(of: saved.stepName),
              saved.stepName != StepName.intro else { return nil }

        func position(_ name: String) -> Int? { order.firstIndex(of: name) }
        func isAfter(_ name: String) -> Bool { position(name).map { index > $0 } ?? false }

        if saved.hasSpoken, let beatIt = position(StepName.beatIt), index <= beatIt {
            return position(StepName.reminder) != nil ? StepName.reminder : saved.stepName
        }
        if !hasTopics, isAfter(StepName.topics) { return StepName.topics }
        if saved.hardestTime == nil, isAfter(StepName.hardestTime) { return StepName.hardestTime }
        if saved.replayHours == nil, isAfter(StepName.replay) { return StepName.replay }
        if saved.stepName == StepName.beatIt, !saved.hasSpoken {
            return position(StepName.nameIt) != nil ? StepName.nameIt : nil
        }
        return saved.stepName
    }
}

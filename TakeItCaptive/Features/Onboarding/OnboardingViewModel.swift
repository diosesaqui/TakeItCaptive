//
//  OnboardingViewModel.swift
//  TakeItCaptive
//
//  Drives the 13-screen onboarding (20 until Dec 2026), retold from
//  SpeakLife's inheritance arm around thoughts:
//
//    Act 1  intro (4 beats, the mark locks) → name
//    Act 2  topics → hardest time → how long it replays (hours)
//    Act 3  bad news (hours a day → days a year) →
//           why (Romans 12:2, then Matthew 4:1-11) →
//           your turn (Mark 4:39, then 2 Corinthians 10:5) →
//           good news (the days back, then Joshua 21:45, Isaiah 26:3)
//    Act 4  name it and answer it (a real capture) → beat it (spoken,
//           counter 1, rating prompt)
//    Act 5  reminders (+ iOS prompt) → paywall
//
//  Cut in Dec 2026 to get people to their first thought sooner: what you
//  do with it, age range, what it's costing and reviewing; four story
//  screens became two, and good news took in the promise.
//
//  Saves its place after every step (Dec 2026), so closing the app partway
//  reopens the same screen instead of the intro. `OnboardingResume` in
//  CaptiveCore picks the step; the saved progress is cleared at the finish.
//
//  Holds no view code. Services come from AppEnvironment, set once by
//  `configure(_:)` when the flow appears.
//

import Foundation
import Combine
import CaptiveCore

@MainActor
final class OnboardingViewModel: ObservableObject {

    // MARK: Steps

    enum Step: Int, CaseIterable {
        // Order is the flow order: `advance(from:)` moves to rawValue + 1.
        case intro = 1, name, topics, hardestTime, replay, badNews, whyStuck,
             yourTurn, goodNews, nameIt, beatIt, reminder, paywall

        /// `step_name` in `onboarding_step_viewed`. The merged screens keep
        /// the name of their first part (why_romans_12_2 now includes how
        /// Jesus answered; your_turn includes the storm; good_news includes
        /// the promise), so funnels by name keep working; step numbers
        /// changed.
        var analyticsName: String {
            switch self {
            case .intro: return "intro"
            case .name: return "name"
            case .topics: return "topics"
            case .hardestTime: return "hardest_time"
            case .replay: return "replay_length"
            case .badNews: return "bad_news"
            case .whyStuck: return "why_romans_12_2"
            case .yourTurn: return "your_turn"
            case .goodNews: return "good_news"
            case .nameIt: return "name_it"
            case .beatIt: return "beat_it"
            case .reminder: return "reminder"
            case .paywall: return "paywall"
            }
        }
    }

    // MARK: Answers

    enum HardestTime: String, CaseIterable, Identifiable {
        case morning, day, night, allTheTime
        var id: String { rawValue }

        var label: String {
            switch self {
            case .morning: return String(localized: "Morning")
            case .day: return String(localized: "During the day")
            case .night: return String(localized: "At night")
            case .allTheTime: return String(localized: "All the time")
            }
        }

        var symbol: String {
            switch self {
            case .morning: return "sunrise.fill"
            case .day: return "sun.max.fill"
            case .night: return "moon.stars.fill"
            case .allTheTime: return "clock.fill"
            }
        }

        /// `UserSettings.hardestHour`: weights the reminders.
        var hour: Int {
            switch self {
            case .morning: return 8
            case .day: return 13
            case .night: return 22
            case .allTheTime: return 21
            }
        }

        var reaction: String {
            switch self {
            case .morning: return String(localized: "Before your feet hit the floor. We'll meet it there.")
            case .day: return String(localized: "In the middle of everything else. It doesn't get the last word.")
            case .night: return String(localized: "Thoughts talk loudest in the dark. They don't get the last word.")
            case .allTheTime: return String(localized: "Then you need an answer that's always in reach.")
            }
        }

        /// "weighted toward ___" on the reminder screen.
        var reminderPhrase: String {
            switch self {
            case .morning: return String(localized: "your mornings")
            case .day: return String(localized: "the middle of your day")
            case .night: return String(localized: "your evenings")
            case .allTheTime: return String(localized: "the times it hits hardest")
            }
        }
    }

    // MARK: - Story answers: replay (Acts 2 and 3)
    //
    // Owned by the story screens. The capture/answer engine does not read
    // these; keep its edits out of this section.

    /// How long the thought replays each day, in hours.
    enum Replay: Int, CaseIterable, Identifiable {
        case anHour = 1, fewHours = 3, mostOfTheDay = 8, dayAndNight = 12
        var id: Int { rawValue }
        var hours: Int { rawValue }

        var label: String {
            switch self {
            case .anHour: return String(localized: "About an hour")
            case .fewHours: return String(localized: "A few hours")
            case .mostOfTheDay: return String(localized: "Most of the day")
            case .dayAndNight: return String(localized: "Day and night")
            }
        }

        var symbol: String {
            switch self {
            case .anHour: return "clock.fill"
            case .fewHours: return "hourglass"
            case .mostOfTheDay: return "sun.max.fill"
            case .dayAndNight: return "moon.stars.fill"
            }
        }
    }

    // MARK: - End of story answers

    // MARK: State

    @Published private(set) var step: Step = .intro
    @Published private(set) var introBeat = 0
    @Published var name = ""
    @Published private(set) var topics: [Topic] = []
    @Published private(set) var hardestTime: HardestTime?
    @Published private(set) var replay: Replay?

    /// Act 4.
    @Published var thoughtText = ""
    @Published private(set) var answer: Answer?
    @Published private(set) var isAnswering = false
    @Published var showsCrisis = false
    /// Claude's calm message when it will not write for the thought. No
    /// answer follows; they may write the thought another way.
    @Published private(set) var declinedMessage: String?
    @Published private(set) var spoken: SpokenResult?
    @Published private(set) var isSavingSpoken = false
    @Published var errorMessage: String?
    /// The rating prompt Beat it earned has been asked for (or skipped).
    private var reviewRequestTaken = false

    /// Act 5.
    @Published private(set) var isRequestingReminders = false

    static let introLines = [
        String(localized: "Your mind is where the battle is."),
        String(localized: "Not every thought that shows up is yours."),
        String(localized: "Jesus answered every one."),
        String(localized: "Now you will too."),
    ]

    private var env: AppEnvironment?
    private var lastLoggedStep: Step?
    private var finished = false

    /// Where `OnboardingProgress` is kept between launches.
    static let progressKey = "onboarding.progress"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    // MARK: Setup

    func configure(_ env: AppEnvironment) {
        guard self.env == nil else { return }
        self.env = env
        let saved = env.settings.settings
        if name.isEmpty { name = saved.name }
        resumeIfSaved(settings: saved)
        stepChanged()
    }

    /// Reopens where they left off when the app was closed partway. Topics
    /// and their name come back from settings, the rest from the saved progress.
    private func resumeIfSaved(settings: UserSettings) {
        guard let progress = loadProgress(),
              let resumedName = OnboardingResume.stepName(for: progress,
                                                          order: Step.allCases.map(\.analyticsName),
                                                          hasTopics: !settings.topics.isEmpty),
              let resumed = Step.allCases.first(where: { $0.analyticsName == resumedName }) else { return }
        topics = settings.topics
        hardestTime = progress.hardestTime.flatMap(HardestTime.init(rawValue:))
        replay = progress.replayHours.flatMap(Replay.init(rawValue:))
        hasSpoken = progress.hasSpoken
        introBeat = Self.introLines.count - 1
        step = resumed
        env?.analytics.track(.onboardingResumed(step: resumed.rawValue, name: resumed.analyticsName))
    }

    // MARK: Saved progress

    /// They spoke their first declaration in this or an earlier launch.
    private var hasSpoken = false

    private func loadProgress() -> OnboardingProgress? {
        guard let data = defaults.data(forKey: Self.progressKey) else { return nil }
        return try? JSONDecoder().decode(OnboardingProgress.self, from: data)
    }

    private func saveProgress() {
        guard !finished else { return }
        let progress = OnboardingProgress(stepName: step.analyticsName,
                                          hardestTime: hardestTime?.rawValue,
                                          replayHours: replay?.hours,
                                          hasSpoken: hasSpoken || spoken != nil)
        if let data = try? JSONEncoder().encode(progress) {
            defaults.set(data, forKey: Self.progressKey)
        }
    }

    private func clearProgress() {
        defaults.removeObject(forKey: Self.progressKey)
    }

    // MARK: Derived

    /// Their name as echoed under the name question, or a stand-in when they
    /// left it empty ("friend" in English; Spanish has no warm word for it
    /// that doesn't guess a gender, so the catalog says "no name").
    var displayName: String {
        OnboardingName.given(name) ?? String(localized: "friend", comment: "Echoed as the answer when no name was typed")
    }

    /// The reaction under the name: with their name, or without one.
    var nameReaction: String {
        OnboardingName.line(name,
                            named: { String(localized: "Hi, \($0). A few quick questions. No need to overthink it.") },
                            unnamed: String(localized: "Hi, friend. A few quick questions. No need to overthink it."))
    }

    var resolvedHardestTime: HardestTime { hardestTime ?? .night }
    var firstTopic: Topic { topics.first ?? .anxiety }

    var topicsSummary: String {
        let names = topics.map(\.displayName)
        guard !names.isEmpty else { return String(localized: "Anxious thoughts") }
        // The first as written, the rest lowercased: "Anxiety, fear, and shame".
        let parts = names.enumerated().map { $0.offset == 0 ? $0.element : $0.element.lowercased() }
        return parts.formatted(.list(type: .and))
    }

    var topicsReaction: String {
        topics.count > 1
            ? String(localized: "That's a lot to carry. You won't carry it alone.")
            : String(localized: "You're not the only one. And it has an answer.")
    }

    // MARK: - Story math and copy (Acts 2 and 3)

    var resolvedReplay: Replay { replay ?? .fewHours }

    /// Their answer, in hours a day.
    var hoursPerDay: Int { resolvedReplay.hours }

    /// Hours a day × 365, in full 24-hour days.
    var daysPerYear: Int {
        Int((Double(hoursPerDay) * 365 / 24).rounded())
    }

    // MARK: - End of story math and copy

    /// The reminder times for the preview, from the same planner that
    /// schedules them, so the preview always matches. Their hardest hour is
    /// already saved, so the slots lean toward it. Minutes after midnight.
    var reminderPreviewMinutes: [Int] {
        var settings = env?.settings.settings ?? UserSettings()
        // Check-ins (on by default) replace the speak-it-again reminders.
        if settings.checkInsEnabled {
            return CheckInSlot.allCases.map { CheckInPlanner.minutes(for: $0, settings: settings) }
        }
        settings.hardestHour = resolvedHardestTime.hour
        return ReminderPlanner.dailySlotMinutes(for: settings).map { $0 % 1440 }
    }

    /// True when "Yes" turns on the morning and evening check-ins rather
    /// than speak-it-again reminders.
    var previewsCheckIns: Bool {
        env?.settings.settings.checkInsEnabled ?? true
    }

    // MARK: Navigation

    /// Moves on from `from` only, so a double tap mid-transition never skips a screen.
    func advance(from: Step) {
        guard step == from, let next = Step(rawValue: from.rawValue + 1) else { return }
        step = next
        stepChanged()
    }

    func tapIntro() {
        guard step == .intro else { return }
        if introBeat < Self.introLines.count - 1 {
            introBeat += 1
        } else {
            advance(from: .intro)
        }
    }

    /// Saves their place, then logs the step once.
    private func stepChanged() {
        saveProgress()
        logStepViewed()
    }

    private func logStepViewed() {
        guard lastLoggedStep != step else { return }
        lastLoggedStep = step
        env?.analytics.track(.onboardingStepViewed(step: step.rawValue, name: step.analyticsName))
    }

    // MARK: Act 1 and 2

    /// The name is optional: an empty field moves on too, saved as "".
    func submitName() {
        let given = OnboardingName.given(name) ?? ""
        env?.settings.update { $0.name = given }
        advance(from: .name)
    }

    func selectTopics(ids: [String]) {
        let picked = ids.compactMap(Topic.init(rawValue:))
        guard !picked.isEmpty else { return }
        topics = picked
        env?.settings.update { $0.topics = picked }
        env?.analytics.track(.onboardingTopicsSelected(topics: picked))
        thoughtText = picked[0].exampleThought
        advance(from: .topics)
    }

    func selectHardestTime(id: String) {
        guard let picked = HardestTime(rawValue: id) else { return }
        hardestTime = picked
        env?.settings.update { $0.hardestHour = picked.hour }
        advance(from: .hardestTime)
    }

    // MARK: - Story questions: replay

    func selectReplay(id: String) {
        guard let hours = Int(id), let picked = Replay(rawValue: hours) else { return }
        replay = picked
        advance(from: .replay)
    }

    // MARK: - End of story questions

    // MARK: Act 4: Name it and answer it

    /// Called when the Name it screen appears: pre-fills the example thought
    /// for their first topic unless they already typed something.
    func prepareThought() {
        if thoughtText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            thoughtText = firstTopic.exampleThought
        }
    }

    var canSubmitThought: Bool {
        !isAnswering && !thoughtText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Safety runs first inside `submit`. A crisis shows the crisis screen and
    /// the flow goes no further: no answer, no counter, no paywall.
    func submitThought() async {
        guard let env, canSubmitThought else { return }
        let text = thoughtText.trimmingCharacters(in: .whitespacesAndNewlines)
        isAnswering = true
        errorMessage = nil
        declinedMessage = nil
        let outcome = await env.capture.submit(thought: text, inputMethod: .typed, isOnboarding: true)
        isAnswering = false
        switch outcome {
        case .crisis:
            answer = nil
            showsCrisis = true
        case .answered(let result):
            answer = result
            Haptics.firm()
        case .declined(let message):
            // A decline stays a decline: no fallback answer. Their words stay
            // in the field so they can say what is underneath it.
            answer = nil
            declinedMessage = message
        case .needsPaywall:
            // The onboarding capture is free, so this should not happen. If it
            // does, skip the capture rather than strand them.
            // TODO(capture): remove once CaptureService is confirmed to never
            // return needsPaywall for isOnboarding.
            step = .reminder
            stepChanged()
        }
    }

    /// After the crisis screen closes they stay here and may write again.
    func crisisDismissed() {
        thoughtText = ""
        answer = nil
        declinedMessage = nil
    }

    func editThoughtAgain() {
        answer = nil
        declinedMessage = nil
    }

    /// Clears the declined message once they start rewording the thought.
    func thoughtTextDidChange() {
        if declinedMessage != nil { declinedMessage = nil }
    }

    // MARK: Act 4: Beat it

    /// The first speaking: stores the thought as the onboarding capture
    /// (free, never counted against the allowance) and counts it.
    func completeSpoken(holdDurationMs: Int) async {
        guard let env, let answer, spoken == nil, !isSavingSpoken else { return }
        isSavingSpoken = true
        errorMessage = nil
        do {
            spoken = try await env.capture.completeCapture(answer, holdDurationMs: holdDurationMs, isOnboarding: true)
            // Saved now, not at the next step: a close on Beat it must not
            // send them back to answer the same thought again.
            hasSpoken = true
            saveProgress()
            // No haptic here: the capture haptic fires once, from the mic on a
            // counted release, or from the Beat it screen for the tap path.
        } catch {
            errorMessage = String(localized: "We couldn't save that one. You can keep going.")
        }
        isSavingSpoken = false
    }

    var spokenCount: Int { spoken?.totalSpoken ?? 1 }

    /// True once, when the first speaking earned the rating prompt. The
    /// screen after Beat it asks; CaptureService already applied the session
    /// rules (never after a crisis entry), so this only makes sure it is
    /// asked at most once.
    func takeEarnedReviewRequest() -> Bool {
        guard !reviewRequestTaken, spoken?.requestReview != nil else { return false }
        reviewRequestTaken = true
        return true
    }

    /// Logged at the moment the prompt is requested.
    func trackReviewRequested() {
        env?.analytics.track(.reviewPromptRequested(placement: .onboarding))
    }

    // MARK: Act 5

    func decideReminders(allow: Bool) async {
        guard let env, !isRequestingReminders else { return }
        isRequestingReminders = true
        var granted = false
        if allow {
            granted = await env.reminders.requestAuthorization()
        }
        env.settings.update { $0.remindersEnabled = granted }
        env.analytics.track(.reminderPermissionAnswered(placement: .onboarding, allowTapped: allow, granted: granted))
        await env.rescheduleReminders()
        isRequestingReminders = false
        advance(from: .reminder)
    }

    // MARK: Finish

    /// After the paywall: onboarding is done for good.
    func finish() {
        guard !finished else { return }
        finished = true
        clearProgress()
        env?.settings.update { $0.hasCompletedOnboarding = true }
        if let env {
            env.analytics.track(.onboardingCompleted(subscribed: env.subscriptions.isSubscribedNow))
        }
    }
}

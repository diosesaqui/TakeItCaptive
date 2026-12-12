//
//  OnboardingViewModel.swift
//  TakeItCaptive
//
//  Drives the 17-screen onboarding, retold from SpeakLife's inheritance arm
//  around thoughts:
//
//    Act 1  intro (4 beats, the mark locks) → name
//    Act 2  topics → hardest time → what you do with it → how long it
//           replays → reviewing
//    Act 3  bad news (days a year) → Romans 12:2 → Matthew 4:1-11 →
//           Mark 4:39 → 2 Corinthians 10:5 → good news (back to zero)
//    Act 4  name it and answer it (a real capture) → beat it (spoken,
//           counter 1, rating prompt)
//    Act 5  reminders (+ iOS prompt) → paywall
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
        case intro = 1, name, topics, hardestTime, response, replay, reviewing,
             badNews, whyStuck, howJesusAnswered, storm, yourTurn, goodNews,
             nameIt, beatIt, reminder, paywall

        /// `step_name` in `onboarding_step_viewed`.
        var analyticsName: String {
            switch self {
            case .intro: return "intro"
            case .name: return "name"
            case .topics: return "topics"
            case .hardestTime: return "hardest_time"
            case .response: return "what_you_do"
            case .replay: return "replay_length"
            case .reviewing: return "reviewing"
            case .badNews: return "bad_news"
            case .whyStuck: return "why_romans_12_2"
            case .howJesusAnswered: return "how_jesus_answered"
            case .storm: return "spoke_to_storm"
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
            case .morning: return "Morning"
            case .day: return "During the day"
            case .night: return "At night"
            case .allTheTime: return "All the time"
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
            case .morning: return "Before your feet hit the floor. We'll meet it there."
            case .day: return "In the middle of everything else. It doesn't get the last word."
            case .night: return "Thoughts talk loudest in the dark. They don't get the last word."
            case .allTheTime: return "Then you need an answer that's always in reach."
            }
        }

        /// "Hits hardest ___" on the reviewing screen.
        var summaryPhrase: String {
            switch self {
            case .morning: return "in the morning"
            case .day: return "during the day"
            case .night: return "at night"
            case .allTheTime: return "all the time"
            }
        }

        /// "weighted toward ___" on the reminder screen.
        var reminderPhrase: String {
            switch self {
            case .morning: return "your mornings"
            case .day: return "the middle of your day"
            case .night: return "your evenings"
            case .allTheTime: return "the times it hits hardest"
            }
        }
    }

    enum Response: String, CaseIterable, Identifiable {
        case argue, ignore, scroll, pray, agree
        var id: String { rawValue }

        var label: String {
            switch self {
            case .argue: return "Argue with it"
            case .ignore: return "Try to ignore it"
            case .scroll: return "Scroll to escape it"
            case .pray: return "Pray about it"
            case .agree: return "End up agreeing with it"
            }
        }

        var symbol: String {
            switch self {
            case .argue: return "bubble.left.and.exclamationmark.bubble.right.fill"
            case .ignore: return "eye.slash.fill"
            case .scroll: return "iphone"
            case .pray: return "hands.sparkles.fill"
            case .agree: return "arrow.uturn.down"
            }
        }

        var reaction: String {
            switch self {
            case .argue: return "Arguing keeps it talking. Jesus didn't argue. He answered."
            case .ignore: return "An ignored thought comes back louder."
            case .scroll: return "Scrolling quiets it for a minute. It doesn't answer it."
            case .pray: return "Good. Now add what Jesus did: answer it out loud."
            case .agree: return "That's an honest answer. It's exactly what we're here to change."
            }
        }
    }

    enum Replay: Int, CaseIterable, Identifiable {
        case fifteen = 15, thirty = 30, hour = 60, twoHours = 120
        var id: Int { rawValue }
        var minutes: Int { rawValue }

        var label: String {
            switch self {
            case .fifteen: return "15 minutes"
            case .thirty: return "30 minutes"
            case .hour: return "1 hour"
            case .twoHours: return "2 hours or more"
            }
        }

        /// For the headline: "Your mind replays it about ___ a day."
        var phrase: String {
            switch self {
            case .fifteen: return "15 minutes"
            case .thirty: return "30 minutes"
            case .hour: return "an hour"
            case .twoHours: return "2 hours"
            }
        }

        /// Their own answer × 365, in full 24-hour days. The only projection
        /// in the flow, and it stops at one year.
        var daysPerYear: Int {
            Int((Double(minutes) * 365 / 1440).rounded())
        }
    }

    // MARK: State

    @Published private(set) var step: Step = .intro
    @Published private(set) var introBeat = 0
    @Published var name = ""
    @Published private(set) var topics: [Topic] = []
    @Published private(set) var hardestTime: HardestTime?
    @Published private(set) var response: Response?
    @Published private(set) var replay: Replay?

    /// Act 4.
    @Published var thoughtText = ""
    @Published private(set) var answer: Answer?
    @Published private(set) var isAnswering = false
    @Published var showsCrisis = false
    @Published private(set) var spoken: SpokenResult?
    @Published private(set) var isSavingSpoken = false
    @Published var errorMessage: String?

    /// Act 5.
    @Published private(set) var isRequestingReminders = false

    static let introLines = [
        "Your mind is where the battle is.",
        "Not every thought that shows up is yours.",
        "Jesus answered every one.",
        "Now you will too.",
    ]

    private var env: AppEnvironment?
    private var lastLoggedStep: Step?
    private var finished = false

    // MARK: Setup

    func configure(_ env: AppEnvironment) {
        guard self.env == nil else { return }
        self.env = env
        let saved = env.settings.settings
        if name.isEmpty { name = saved.name }
        logStepViewed()
    }

    // MARK: Derived

    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "friend" : trimmed
    }

    var resolvedReplay: Replay { replay ?? .thirty }
    var resolvedHardestTime: HardestTime { hardestTime ?? .night }
    var firstTopic: Topic { topics.first ?? .anxiety }
    var daysPerYear: Int { resolvedReplay.daysPerYear }

    var topicsSummary: String {
        let names = topics.map(\.displayName)
        switch names.count {
        case 0: return "Anxious thoughts"
        case 1: return names[0]
        case 2: return "\(names[0]) and \(names[1].lowercased())"
        default:
            let head = names.dropLast().enumerated().map { $0.offset == 0 ? $0.element : $0.element.lowercased() }
            return head.joined(separator: ", ") + " and " + (names.last ?? "").lowercased()
        }
    }

    var topicsReaction: String {
        topics.count > 1
            ? "That's a lot to carry. You won't carry it alone."
            : "You're not the only one. And it has an answer."
    }

    var reviewSummary: String {
        let when = resolvedHardestTime == .allTheTime
            ? "Hits all the time"
            : "Hits hardest \(resolvedHardestTime.summaryPhrase)"
        return "\(topicsSummary). \(when). About \(resolvedReplay.phrase) a day replaying it."
    }

    /// The reminder times for the preview, from the same planner that
    /// schedules them, so the preview always matches. Their hardest hour is
    /// already saved, so the slots lean toward it. Minutes after midnight.
    var reminderPreviewMinutes: [Int] {
        var settings = env?.settings.settings ?? UserSettings()
        settings.hardestHour = resolvedHardestTime.hour
        return ReminderPlanner.dailySlotMinutes(for: settings).map { $0 % 1440 }
    }

    // MARK: Navigation

    /// Moves on from `from` only, so a double tap mid-transition never skips a screen.
    func advance(from: Step) {
        guard step == from, let next = Step(rawValue: from.rawValue + 1) else { return }
        step = next
        logStepViewed()
    }

    func tapIntro() {
        guard step == .intro else { return }
        if introBeat < Self.introLines.count - 1 {
            introBeat += 1
        } else {
            advance(from: .intro)
        }
    }

    private func logStepViewed() {
        guard lastLoggedStep != step else { return }
        lastLoggedStep = step
        env?.analytics.track(.onboardingStepViewed(step: step.rawValue, name: step.analyticsName))
    }

    // MARK: Act 1 and 2

    func submitName() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        env?.settings.update { $0.name = trimmed }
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

    func selectResponse(id: String) {
        guard let picked = Response(rawValue: id) else { return }
        response = picked
        advance(from: .response)
    }

    func selectReplay(id: String) {
        guard let minutes = Int(id), let picked = Replay(rawValue: minutes) else { return }
        replay = picked
        advance(from: .replay)
    }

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
        let outcome = await env.capture.submit(thought: text, inputMethod: .typed, isOnboarding: true)
        isAnswering = false
        switch outcome {
        case .crisis:
            answer = nil
            showsCrisis = true
        case .answered(let result):
            answer = result
            Haptics.firm()
        case .needsPaywall:
            // The onboarding capture is free, so this should not happen. If it
            // does, skip the capture rather than strand them.
            // TODO(capture): remove once CaptureService is confirmed to never
            // return needsPaywall for isOnboarding.
            step = .reminder
            logStepViewed()
        }
    }

    /// After the crisis screen closes they stay here and may write again.
    func crisisDismissed() {
        thoughtText = ""
        answer = nil
    }

    func editThoughtAgain() {
        answer = nil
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
            // No haptic here: the capture haptic fires once, from the mic on a
            // counted release, or from the Beat it screen for the tap path.
        } catch {
            errorMessage = "We couldn't save that one. You can keep going."
        }
        isSavingSpoken = false
    }

    var spokenCount: Int { spoken?.totalSpoken ?? 1 }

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
        await env.rescheduleReminders()
        isRequestingReminders = false
        advance(from: .reminder)
    }

    // MARK: Finish

    /// After the paywall: onboarding is done for good.
    func finish() {
        guard !finished else { return }
        finished = true
        env?.settings.update { $0.hasCompletedOnboarding = true }
    }
}

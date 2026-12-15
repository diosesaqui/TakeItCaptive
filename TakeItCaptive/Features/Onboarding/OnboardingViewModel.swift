//
//  OnboardingViewModel.swift
//  TakeItCaptive
//
//  Drives the 20-screen onboarding, retold from SpeakLife's inheritance arm
//  around thoughts:
//
//    Act 1  intro (4 beats, the mark locks) → name
//    Act 2  topics → hardest time → what you do with it → how long it
//           replays (hours) → age range → what it's costing → reviewing
//    Act 3  bad news (hours a day → days a year → years of life) →
//           Romans 12:2 → Matthew 4:1-11 → Mark 4:39 →
//           2 Corinthians 10:5 → good news (the years back) →
//           the promise (Joshua 21:45, Isaiah 26:3)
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
        // Order is the flow order: `advance(from:)` moves to rawValue + 1.
        case intro = 1, name, topics, hardestTime, response, replay, age, costs,
             reviewing, badNews, whyStuck, howJesusAnswered, storm, yourTurn,
             goodNews, promise, nameIt, beatIt, reminder, paywall

        /// `step_name` in `onboarding_step_viewed`.
        var analyticsName: String {
            switch self {
            case .intro: return "intro"
            case .name: return "name"
            case .topics: return "topics"
            case .hardestTime: return "hardest_time"
            case .response: return "what_you_do"
            case .replay: return "replay_length"
            case .age: return "age_range"
            case .costs: return "what_it_costs"
            case .reviewing: return "reviewing"
            case .badNews: return "bad_news"
            case .whyStuck: return "why_romans_12_2"
            case .howJesusAnswered: return "how_jesus_answered"
            case .storm: return "spoke_to_storm"
            case .yourTurn: return "your_turn"
            case .goodNews: return "good_news"
            case .promise: return "promise"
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

        /// "Hits hardest ___" on the reviewing screen.
        var summaryPhrase: String {
            switch self {
            case .morning: return String(localized: "in the morning")
            case .day: return String(localized: "during the day")
            case .night: return String(localized: "at night")
            case .allTheTime: return String(localized: "all the time")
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

    enum Response: String, CaseIterable, Identifiable {
        case argue, ignore, scroll, pray, agree
        var id: String { rawValue }

        var label: String {
            switch self {
            case .argue: return String(localized: "Argue with it")
            case .ignore: return String(localized: "Try to ignore it")
            case .scroll: return String(localized: "Scroll to escape it")
            case .pray: return String(localized: "Pray about it")
            case .agree: return String(localized: "End up agreeing with it")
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
            case .argue: return String(localized: "Arguing keeps it talking. Jesus didn't argue. He answered.")
            case .ignore: return String(localized: "An ignored thought comes back louder.")
            case .scroll: return String(localized: "Scrolling quiets it for a minute. It doesn't answer it.")
            case .pray: return String(localized: "Good. Now add what Jesus did: answer it out loud.")
            case .agree: return String(localized: "That's an honest answer. It's exactly what we're here to change.")
            }
        }
    }

    // MARK: - Story answers: replay, age, costs (Acts 2 and 3)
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

        /// Typed above the age question.
        var reaction: String {
            switch self {
            case .anHour: return String(localized: "An hour a day. It adds up faster than it feels.")
            case .fewHours: return String(localized: "A few hours, every day. That's a heavy thing to carry.")
            case .mostOfTheDay: return String(localized: "Most of the day. No wonder you're worn out.")
            case .dayAndNight: return String(localized: "Day and night. Then it's been taking your rest too.")
            }
        }
    }

    /// Asked only for the years-ahead math. Held in memory for this flow,
    /// never saved, never sent to analytics.
    enum AgeRange: String, CaseIterable, Identifiable {
        case from18to24 = "18_24", from25to34 = "25_34", from35to44 = "35_44",
             from45to54 = "45_54", over55 = "55_plus"
        var id: String { rawValue }

        var label: String {
            switch self {
            case .from18to24: return String(localized: "18\u{2013}24")
            case .from25to34: return String(localized: "25\u{2013}34")
            case .from35to44: return String(localized: "35\u{2013}44")
            case .from45to54: return String(localized: "45\u{2013}54")
            case .over55: return String(localized: "55+")
            }
        }

        /// The middle of the range, in years.
        var midpoint: Int {
            switch self {
            case .from18to24: return 21
            case .from25to34: return 30
            case .from35to44: return 40
            case .from45to54: return 50
            case .over55: return 62
            }
        }

        /// Years to 80 from the midpoint, never fewer than 10.
        var yearsAhead: Int { max(10, 80 - midpoint) }
    }

    /// What the thought is costing them, reflected back on the pain screens.
    enum Cost: String, CaseIterable, Identifiable {
        case sleep, peace, joy, health, relationships, focus, timeWithGod
        var id: String { rawValue }

        /// The chip.
        var label: String {
            switch self {
            case .sleep: return String(localized: "Sleep")
            case .peace: return String(localized: "Peace")
            case .joy: return String(localized: "Joy")
            case .health: return String(localized: "Health")
            case .relationships: return String(localized: "Relationships")
            case .focus: return String(localized: "Focus")
            case .timeWithGod: return String(localized: "Time with God")
            }
        }

        /// "It's taking ___." One item of the list.
        var possessive: String {
            switch self {
            case .sleep: return String(localized: "your sleep")
            case .peace: return String(localized: "your peace")
            case .joy: return String(localized: "your joy")
            case .health: return String(localized: "your health")
            case .relationships: return String(localized: "your relationships")
            case .focus: return String(localized: "your focus")
            case .timeWithGod: return String(localized: "your time with God")
            }
        }
    }

    /// Story state. Lives here, apart from the capture state below.
    @Published private(set) var ageRange: AgeRange?
    @Published private(set) var costs: [Cost] = []

    // MARK: - End of story answers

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

    // MARK: Setup

    func configure(_ env: AppEnvironment) {
        guard self.env == nil else { return }
        self.env = env
        let saved = env.settings.settings
        if name.isEmpty { name = saved.name }
        logStepViewed()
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

    /// The reviewing screen's last line: with their name, or without one.
    var helpLine: String {
        OnboardingName.line(name,
                            named: { String(localized: "I can help with that, \($0).") },
                            unnamed: String(localized: "I can help with that, friend."))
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
    var resolvedAgeRange: AgeRange { ageRange ?? .from35to44 }
    /// What they picked, or peace when nothing was (the chips need one).
    var resolvedCosts: [Cost] { costs.isEmpty ? [.peace] : costs }

    /// Their answer, in hours a day.
    var hoursPerDay: Int { resolvedReplay.hours }

    /// Hours a day × 365, in full 24-hour days.
    var daysPerYear: Int {
        Int((Double(hoursPerDay) * 365 / 24).rounded())
    }

    /// Years from their age-range midpoint to 80, never fewer than 10.
    var yearsAhead: Int { resolvedAgeRange.yearsAhead }

    /// hours / 24 × years ahead: to one decimal under 10, whole from 10 up.
    var yearsOfLife: Double {
        let exact = Double(hoursPerDay) / 24 * Double(yearsAhead)
        let tenths = (exact * 10).rounded() / 10
        return tenths < 10 ? tenths : exact.rounded()
    }

    /// 0 or 1: how many decimals `yearsOfLife` shows.
    var yearsFractionDigits: Int {
        yearsOfLife < 10 && yearsOfLife.rounded() != yearsOfLife ? 1 : 0
    }

    /// `yearsOfLife` written for the reader's locale: "5.8", "20".
    var yearsOfLifeText: String {
        yearsOfLife.formatted(.number.precision(.fractionLength(yearsFractionDigits)))
    }

    /// "your sleep, your peace, and your joy" in the reader's language.
    var costsList: String {
        resolvedCosts.map(\.possessive).formatted(.list(type: .and))
    }

    /// "It's taking your sleep, your peace, and your joy."
    var costsLine: String {
        String(localized: "It's taking \(costsList).")
    }

    /// The costs echoed under the question: "Your sleep, your peace, and your joy".
    var costsEcho: String {
        let list = costsList
        return list.prefix(1).uppercased() + String(list.dropFirst())
    }

    var reviewSummary: String {
        let when = resolvedHardestTime == .allTheTime
            ? String(localized: "Hits all the time.")
            : String(localized: "Hits hardest \(resolvedHardestTime.summaryPhrase).")
        let hours = String(localized: "About \(hoursPerDay) hours a day replaying it.")
        let taking = String(localized: "Taking \(costsList).")
        return [String(localized: "\(topicsSummary)."), when, hours, taking].joined(separator: " ")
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

    func selectResponse(id: String) {
        guard let picked = Response(rawValue: id) else { return }
        response = picked
        advance(from: .response)
    }

    // MARK: - Story questions: replay, age, costs

    func selectReplay(id: String) {
        guard let hours = Int(id), let picked = Replay(rawValue: hours) else { return }
        replay = picked
        advance(from: .replay)
    }

    /// Kept in memory only: not saved to settings, not sent to analytics.
    func selectAge(id: String) {
        guard let picked = AgeRange(rawValue: id) else { return }
        ageRange = picked
        advance(from: .age)
    }

    func selectCosts(ids: [String]) {
        let picked = ids.compactMap(Cost.init(rawValue:))
        guard !picked.isEmpty else { return }
        costs = picked
        advance(from: .costs)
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
            logStepViewed()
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
        env?.settings.update { $0.hasCompletedOnboarding = true }
        if let env {
            env.analytics.track(.onboardingCompleted(subscribed: env.subscriptions.isSubscribedNow))
        }
    }
}

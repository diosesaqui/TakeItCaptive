import Foundation

// Narrow protocols. Screens and view models depend on these, never on a
// concrete service, so any implementation (live, RevenueCat, test fake) can
// stand in for another. `AppEnvironment` in the app target builds the live set.

// MARK: - Safety

public enum SafetyVerdict: Equatable, Sendable {
    /// No crisis signs. The thought may go on to an answer.
    case clear
    /// Self-harm, suicide or harm to others. Route to the crisis screen: no
    /// answer, no counter, no paywall.
    case crisis
}

public protocol SafetyChecking: Sendable {
    func assess(_ text: String) -> SafetyVerdict
}

// MARK: - Answers

/// One way to write the answer for a thought. Implementations, tried in
/// order by `AnswerEngine`: Claude via the server proxy
/// (`ClaudeProxyAnswerProvider` in the app), then the reviewed library
/// (`LibraryAnswerProvider`), which never fails while it has pairs. A new
/// provider is a new type, not an edit.
public protocol AnswerProvider: Sendable {
    var source: AnswerSource { get }
    /// Returns nil (or throws) when this provider is unavailable or has no
    /// usable answer, so the engine moves on. Returns `.declined` only for a
    /// real refusal: the engine then stops and shows no answer.
    func write(for request: AnswerRequest) async throws -> ProviderReply?
}

public protocol AnswerProducing: Sendable {
    func answer(for request: AnswerRequest) async -> AnswerOutcome
}

// MARK: - Entitlements

/// The one thing most screens need to know about purchases.
public protocol EntitlementChecking: Sendable {
    var isSubscribed: Bool { get async }
}

// MARK: - Storage

public protocol StorageService: Sendable {
    /// Every thought, newest first.
    func allThoughts() async throws -> [ThoughtRecord]
    func thought(id: UUID) async throws -> ThoughtRecord?
    func insert(_ record: ThoughtRecord) async throws
    /// Adds one to `timesSpoken` and stamps `lastSpokenAt`. Returns the update.
    @discardableResult
    func recordSpoken(thoughtID: UUID, at date: Date) async throws -> ThoughtRecord
    func setOvercome(thoughtID: UUID, _ overcome: Bool, at date: Date) async throws
    /// "It came back": appends `date` to the thought's `returnDates`.
    /// Returns the update.
    @discardableResult
    func recordReturn(thoughtID: UUID, at date: Date) async throws -> ThoughtRecord
}

public extension StorageService {
    /// The Home counter: every declaration ever spoken. Never resets.
    func totalSpoken() async throws -> Int {
        try await allThoughts().reduce(0) { $0 + $1.timesSpoken }
    }

    /// Captures made after onboarding, for the free allowance, the bridge card
    /// and the review prompt.
    func postOnboardingCaptureCount() async throws -> Int {
        try await allThoughts().filter { !$0.isOnboardingCapture }.count
    }

    /// Library pairs answered within the window, so they are not repeated.
    /// Answers Claude wrote carry no pair id and are left out.
    func recentPairIDs(within interval: TimeInterval = 14 * 24 * 3600, now: Date = Date()) async throws -> Set<String> {
        let cutoff = now.addingTimeInterval(-interval)
        return Set(try await allThoughts().filter { $0.createdAt >= cutoff && !$0.pairID.isEmpty }.map(\.pairID))
    }
}

// MARK: - Settings

public struct UserSettings: Codable, Equatable, Sendable {
    public var name: String
    public var topics: [Topic]
    /// Hour of day (0-23) the thought hits hardest; weights reminders.
    public var hardestHour: Int
    public var remindersPerDay: Int
    /// Waking window for reminders, hours 0-23.
    public var wakeHour: Int
    public var sleepHour: Int
    public var translation: BibleTranslation
    public var hasCompletedOnboarding: Bool
    public var remindersEnabled: Bool
    /// Answers handed out after onboarding, spoken or not. The free allowance
    /// counts these, so leaving an answer without speaking it still uses it.
    public var answersGivenAfterOnboarding: Int
    /// Morning and evening check-ins. While on, they replace the repeated
    /// "speak it again" reminders (`CheckInPlanner.replacesSpeakReminders`).
    /// On by default, also for settings saved before this existed.
    public var checkInsEnabled: Bool

    public static let remindersPerDayRange = 3...10

    public init(name: String = "", topics: [Topic] = [], hardestHour: Int = 21,
                remindersPerDay: Int = 5, wakeHour: Int = 7, sleepHour: Int = 22,
                translation: BibleTranslation = .niv, hasCompletedOnboarding: Bool = false,
                remindersEnabled: Bool = false, answersGivenAfterOnboarding: Int = 0,
                checkInsEnabled: Bool = true) {
        self.name = name
        self.topics = topics
        self.hardestHour = hardestHour
        self.remindersPerDay = min(max(remindersPerDay, Self.remindersPerDayRange.lowerBound),
                                   Self.remindersPerDayRange.upperBound)
        self.wakeHour = wakeHour
        self.sleepHour = sleepHour
        self.translation = translation
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.remindersEnabled = remindersEnabled
        self.answersGivenAfterOnboarding = answersGivenAfterOnboarding
        self.checkInsEnabled = checkInsEnabled
    }

    private enum CodingKeys: String, CodingKey {
        case name, topics, hardestHour, remindersPerDay, wakeHour, sleepHour, translation
        case hasCompletedOnboarding, remindersEnabled, answersGivenAfterOnboarding, checkInsEnabled
    }

    /// Settings saved by an earlier build have no answer count, so it reads
    /// as 0 instead of failing the whole decode (which would reset onboarding).
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        topics = try c.decode([Topic].self, forKey: .topics)
        hardestHour = try c.decode(Int.self, forKey: .hardestHour)
        remindersPerDay = try c.decode(Int.self, forKey: .remindersPerDay)
        wakeHour = try c.decode(Int.self, forKey: .wakeHour)
        sleepHour = try c.decode(Int.self, forKey: .sleepHour)
        translation = try c.decode(BibleTranslation.self, forKey: .translation)
        hasCompletedOnboarding = try c.decode(Bool.self, forKey: .hasCompletedOnboarding)
        remindersEnabled = try c.decode(Bool.self, forKey: .remindersEnabled)
        answersGivenAfterOnboarding = try c.decodeIfPresent(Int.self, forKey: .answersGivenAfterOnboarding) ?? 0
        checkInsEnabled = try c.decodeIfPresent(Bool.self, forKey: .checkInsEnabled) ?? true
    }
}

public protocol SettingsStoring: AnyObject, Sendable {
    var settings: UserSettings { get }
    func update(_ change: (inout UserSettings) -> Void)
}

// MARK: - Reminders

public protocol ReminderScheduling: Sendable {
    /// Asks for notification permission. Returns whether it was granted.
    func requestAuthorization() async -> Bool
    /// Replaces every pending "speak it again" reminder from the current
    /// thoughts and settings. Call after a capture, an Overcome toggle, a
    /// settings change, a purchase, and on every app launch (rolling window).
    func reschedule(thoughts: [ThoughtRecord], settings: UserSettings, isSubscribed: Bool) async
    /// The local notification 24 hours before the free trial ends.
    func scheduleTrialEndingReminder(trialEndsAt: Date) async
    func cancelAll() async
}

// MARK: - Analytics

public protocol AnalyticsTracking: Sendable {
    func track(_ event: AnalyticsEvent)
}

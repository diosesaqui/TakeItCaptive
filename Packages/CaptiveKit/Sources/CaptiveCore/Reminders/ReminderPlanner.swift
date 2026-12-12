import Foundation

/// One "speak it again" local notification to schedule.
public struct PlannedReminder: Equatable, Hashable, Sendable {
    public let thoughtID: UUID
    public let fireDate: Date
    /// Deterministic: `speak-<thought uuid>-<fire date in whole epoch minutes>`.
    /// Every reminder id starts with `ReminderPlanner.identifierPrefix`, so the
    /// scheduler can find and replace them all.
    public let identifier: String

    public init(thoughtID: UUID, fireDate: Date, identifier: String) {
        self.thoughtID = thoughtID
        self.fireDate = fireDate
        self.identifier = identifier
    }
}

/// Pure scheduling math for the "speak it again" reminders. No notification
/// framework here: `LocalReminderService` in the app turns the plan into
/// requests.
///
/// Rules
/// - Nothing when reminders are disabled, or there is no active thought.
/// - Only thoughts not marked Overcome get reminders.
/// - Free users get reminders for one thought: their first ACTIVE thought,
///   meaning the earliest `createdAt` among thoughts not marked Overcome.
///   Decision: when they mark that one Overcome, their next-oldest active
///   thought takes its place, so a free user always has one thought being
///   answered (the spec's "the user's active thought") instead of losing
///   reminders for good.
/// - Subscribers get reminders for every active thought, rotated slot by slot
///   (oldest first). The rotation is keyed to the calendar day and slot, so a
///   reschedule does not reshuffle which thought a given time belongs to.
/// - `remindersPerDay` (clamped to 3-10) slots a day, spread evenly across the
///   waking window [wakeHour, sleepHour). The window may cross midnight
///   (for example 18 to 2); wakeHour == sleepHour means all day.
/// - Weighting: the slot nearest `hardestHour` is moved to exactly
///   `hardestHour:00`, so one reminder lands when the thought hits hardest and
///   the rest stay evenly spaced. If `hardestHour` falls outside the window,
///   that slot goes to the nearer edge of the window (wake time, or 30 minutes
///   before sleep).
/// - Rolling window: plan forward from `now`, day by day, until the cap
///   (default 60; iOS keeps at most 64 pending requests, leaving room for the
///   trial reminder). Never a fire date at or before `now`. The app replans on
///   every launch, capture, Overcome toggle, settings change and purchase.
public enum ReminderPlanner {
    public static let identifierPrefix = "speak-"
    /// iOS allows 64 pending local notifications; keep room for the trial one.
    public static let defaultCap = 60
    /// Safety bound on the day loop. 60 reminders at 3 a day need 21 days.
    static let maxDaysAhead = 62
    /// Where the hardest-hour slot goes when that hour is after the window.
    static let beforeSleepMinutes = 30
    static let minutesPerDay = 24 * 60

    public static func plan(thoughts: [ThoughtRecord],
                            settings: UserSettings,
                            isSubscribed: Bool,
                            now: Date = Date(),
                            calendar: Calendar = .current,
                            cap: Int = defaultCap) -> [PlannedReminder] {
        guard settings.remindersEnabled, cap > 0 else { return [] }
        let reminded = remindedThoughts(thoughts, isSubscribed: isSubscribed)
        guard !reminded.isEmpty else { return [] }
        let slots = dailySlotMinutes(for: settings)
        guard !slots.isEmpty else { return [] }

        let today = calendar.startOfDay(for: now)
        let todayNumber = dayNumber(of: today, calendar: calendar)

        var result: [PlannedReminder] = []
        result.reserveCapacity(cap)
        // Start at yesterday: when the window crosses midnight, yesterday's
        // late slots fire early this morning and may still be ahead of `now`.
        var dayOffset = -1
        while result.count < cap && dayOffset < maxDaysAhead {
            defer { dayOffset += 1 }
            guard let dayStart = calendar.date(byAdding: .day, value: dayOffset, to: today) else { continue }
            for (slotIndex, minute) in slots.enumerated() {
                if result.count >= cap { break }
                guard let fire = fireDate(dayStart: dayStart, windowMinute: minute, calendar: calendar),
                      fire > now else { continue }
                let rotation = (todayNumber + dayOffset) * slots.count + slotIndex
                let thought = reminded[positiveModulo(rotation, reminded.count)]
                result.append(PlannedReminder(thoughtID: thought.id,
                                              fireDate: fire,
                                              identifier: identifier(thoughtID: thought.id, fireDate: fire)))
            }
        }
        return result
    }

    /// The thoughts that get reminders, oldest first: every active thought for
    /// a subscriber, the oldest active one for a free user.
    public static func remindedThoughts(_ thoughts: [ThoughtRecord], isSubscribed: Bool) -> [ThoughtRecord] {
        var seen = Set<UUID>()
        let active = thoughts
            .filter { !$0.isOvercome }
            .sorted { lhs, rhs in
                if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
                return lhs.id.uuidString < rhs.id.uuidString
            }
            .filter { seen.insert($0.id).inserted }
        return isSubscribed ? active : Array(active.prefix(1))
    }

    /// Minutes after the start of the window's day, ascending. Values of 1440
    /// or more fall on the next calendar day (a window that crosses midnight).
    public static func dailySlotMinutes(for settings: UserSettings) -> [Int] {
        let window = wakingWindow(for: settings)
        let length = window.end - window.start
        guard length > 0 else { return [] }
        let range = UserSettings.remindersPerDayRange
        let count = min(max(settings.remindersPerDay, range.lowerBound), range.upperBound)

        // Evenly spaced: each slot sits in the middle of its share of the window.
        var slots = (0..<count).map { index in
            window.start + Int((Double(index) + 0.5) * Double(length) / Double(count))
        }

        let hardest = hardestMinute(for: settings, window: window)
        var nearestIndex = 0
        for index in slots.indices where abs(slots[index] - hardest) < abs(slots[nearestIndex] - hardest) {
            nearestIndex = index
        }
        slots[nearestIndex] = hardest

        return Array(Set(slots)).sorted()
    }

    public static func identifier(thoughtID: UUID, fireDate: Date) -> String {
        let epochMinutes = Int((fireDate.timeIntervalSince1970 / 60).rounded(.down))
        return "\(identifierPrefix)\(thoughtID.uuidString)-\(epochMinutes)"
    }

    // MARK: - Internals

    /// [start, end) in minutes from the start of the window's day.
    static func wakingWindow(for settings: UserSettings) -> (start: Int, end: Int) {
        let start = clampHour(settings.wakeHour) * 60
        var end = clampHour(settings.sleepHour) * 60
        if end <= start { end += minutesPerDay }
        return (start, end)
    }

    static func hardestMinute(for settings: UserSettings, window: (start: Int, end: Int)) -> Int {
        var minute = clampHour(settings.hardestHour) * 60
        if minute < window.start { minute += minutesPerDay }
        if minute < window.end { return minute }
        // Outside the window: minute is in [end, start + 1440). Go to the
        // nearer edge.
        let afterSleep = minute - window.end
        let beforeWake = window.start + minutesPerDay - minute
        if afterSleep <= beforeWake {
            return max(window.start, window.end - beforeSleepMinutes)
        }
        return window.start
    }

    static func fireDate(dayStart: Date, windowMinute: Int, calendar: Calendar) -> Date? {
        let extraDays = windowMinute / minutesPerDay
        let minuteOfDay = windowMinute % minutesPerDay
        guard let day = calendar.date(byAdding: .day, value: extraDays, to: dayStart) else { return nil }
        return calendar.date(bySettingHour: minuteOfDay / 60, minute: minuteOfDay % 60, second: 0, of: day)
    }

    /// Whole days from 1 Jan 1970 (in `calendar`'s time zone) to `day`.
    static func dayNumber(of day: Date, calendar: Calendar) -> Int {
        let reference = calendar.startOfDay(for: Date(timeIntervalSince1970: 0))
        return calendar.dateComponents([.day], from: reference, to: day).day ?? 0
    }

    static func clampHour(_ hour: Int) -> Int {
        min(max(hour, 0), 23)
    }

    static func positiveModulo(_ value: Int, _ modulus: Int) -> Int {
        let remainder = value % modulus
        return remainder >= 0 ? remainder : remainder + modulus
    }
}

import Foundation

// MARK: - It came back

/// How often a saved thought has come back, from the dates the user tapped
/// "It came back". The proof the skill is growing: a lie that used to show
/// up daily now shows up weekly.
///
/// Pure value math, so it can be tested anywhere. "Weeks" are rolling
/// seven-day windows ending now, not calendar weeks, so the newest bar always
/// means "the last 7 days" in every locale.
public struct RecurrenceSummary: Equatable, Sendable {
    /// Every return, oldest first.
    public let returnDates: [Date]

    public init(returnDates: [Date]) {
        self.returnDates = returnDates.sorted()
    }

    /// Times it came back (the capture itself is not counted).
    public var times: Int { returnDates.count }

    /// The latest return, if any.
    public var last: Date? { returnDates.last }

    /// Whole days since the latest return, by calendar day (0 = today).
    /// Nil when it never came back.
    public func daysSinceLast(now: Date = Date(), calendar: Calendar = .current) -> Int? {
        guard let last else { return nil }
        let from = calendar.startOfDay(for: last)
        let to = calendar.startOfDay(for: now)
        return max(0, calendar.dateComponents([.day], from: from, to: to).day ?? 0)
    }

    /// Returns in each of the last `weeks` rolling seven-day windows, oldest
    /// first; the last element is the last 7 days. Returns in the future
    /// (a clock change) count in the newest window.
    public func weeklyCounts(weeks: Int = 6, now: Date = Date()) -> [Int] {
        guard weeks > 0 else { return [] }
        var counts = Array(repeating: 0, count: weeks)
        let week: TimeInterval = 7 * 24 * 3600
        for date in returnDates {
            let age = now.timeIntervalSince(date)
            let index = age < 0 ? 0 : Int(age / week)
            guard index < weeks else { continue }
            counts[weeks - 1 - index] += 1
        }
        return counts
    }

    /// Returns within the last `interval` seconds.
    public func returns(within interval: TimeInterval, now: Date = Date()) -> Int {
        let cutoff = now.addingTimeInterval(-interval)
        return returnDates.filter { $0 >= cutoff }.count
    }

    /// True once there is something to show: it has come back at least once.
    public var hasReturned: Bool { !returnDates.isEmpty }

    /// Fading: it came back before, and less in the last two weeks than in
    /// the two weeks before them. Shown as "Losing ground".
    public func isFading(now: Date = Date()) -> Bool {
        let counts = weeklyCounts(weeks: 4, now: now)
        let recent = counts[2] + counts[3]
        let before = counts[0] + counts[1]
        return before > 0 && recent < before
    }
}

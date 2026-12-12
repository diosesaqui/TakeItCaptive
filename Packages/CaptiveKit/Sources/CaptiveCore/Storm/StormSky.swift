import Foundation

/// The sky over Home, the widget and the storm notifications, all worked out
/// from one saved value, `lastSpokenAt` (the last storm won), so the three
/// always agree with no server.
///
/// | Time since last win | Sky                       | Notification |
/// | 0 to 24 hours       | clear, golden (stage 4)   | none         |
/// | 24 hours            | gathering (stage 1)       | 1            |
/// | 48 hours            | building (stage 2)        | 2            |
/// | 4 days and more     | raging (stage 3)          | 3, then none |
public enum SkyState: Equatable, Sendable {
    /// Never played Storm mode.
    case firstStorm
    /// Clear after a win, until `until`.
    case clear(until: Date)
    case gathering
    case building
    case raging

    public var stage: StormStage {
        switch self {
        case .firstStorm, .gathering: return .gathering
        case .clear: return .breaking
        case .building: return .building
        case .raging: return .raging
        }
    }

    /// Analytics and notification value.
    public var name: String {
        switch self {
        case .firstStorm: return "first_storm"
        case .clear: return "clear"
        case .gathering: return "gathering"
        case .building: return "building"
        case .raging: return "raging"
        }
    }
}

public enum StormSky {

    public static let gatheringAfter: TimeInterval = 24 * 3600
    public static let buildingAfter: TimeInterval = 48 * 3600
    public static let ragingAfter: TimeInterval = 96 * 3600
    /// A player coming back this long after their last win gets the comeback
    /// round: one fewer strike, and "The storm had to bow. Welcome back."
    public static let comebackAfter: TimeInterval = buildingAfter

    public static func state(lastSpokenAt: Date?, now: Date = Date()) -> SkyState {
        guard let last = lastSpokenAt else { return .firstStorm }
        let elapsed = now.timeIntervalSince(last)
        if elapsed < gatheringAfter { return .clear(until: last.addingTimeInterval(gatheringAfter)) }
        if elapsed < buildingAfter { return .gathering }
        if elapsed < ragingAfter { return .building }
        return .raging
    }

    /// Whole hours of clear sky left, rounded up ("Clear for 14 hours"); nil
    /// when the sky is not clear.
    public static func clearHoursLeft(lastSpokenAt: Date?, now: Date = Date()) -> Int? {
        guard case .clear(let until) = state(lastSpokenAt: lastSpokenAt, now: now) else { return nil }
        return max(1, Int((until.timeIntervalSince(now) / 3600).rounded(.up)))
    }

    public static func isComeback(lastSpokenAt: Date?, now: Date = Date()) -> Bool {
        guard let last = lastSpokenAt else { return false }
        return now.timeIntervalSince(last) >= comebackAfter
    }

    // MARK: - Notifications

    public enum ReturnKind: String, CaseIterable, Sendable {
        case gathering, building, raging
    }

    public struct PlannedReturn: Equatable, Sendable {
        public let kind: ReturnKind
        public let fireDate: Date
        /// "storm-return-gathering" and so on, fixed so a win replaces them.
        public var identifier: String { StormSky.notificationIdentifierPrefix + kind.rawValue }
    }

    public static let notificationIdentifierPrefix = "storm-return-"

    /// The three storm notifications for a win at `lastSpokenAt`: one on the
    /// day each threshold passes, at the player's chosen hour, never before
    /// the sky has actually changed (so the first `hour:00` at or after the
    /// threshold). Nothing after day 4. Only future dates are returned.
    public static func notificationPlan(lastSpokenAt: Date, hour: Int, now: Date = Date(),
                                        calendar: Calendar = .current) -> [PlannedReturn] {
        let thresholds: [(ReturnKind, TimeInterval)] = [
            (.gathering, gatheringAfter), (.building, buildingAfter), (.raging, ragingAfter),
        ]
        let clampedHour = min(max(hour, 0), 23)
        return thresholds.compactMap { kind, offset in
            let threshold = lastSpokenAt.addingTimeInterval(offset)
            guard let fire = firstOccurrence(ofHour: clampedHour, onOrAfter: threshold, calendar: calendar),
                  fire > now else { return nil }
            return PlannedReturn(kind: kind, fireDate: fire)
        }
    }

    static func firstOccurrence(ofHour hour: Int, onOrAfter date: Date, calendar: Calendar) -> Date? {
        let day = calendar.startOfDay(for: date)
        guard let sameDay = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day) else { return nil }
        if sameDay >= date { return sameDay }
        guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { return nil }
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: next)
    }

    // MARK: - Widget

    /// Dates the widget must redraw at: now, every hour while the sky is clear
    /// (so "Clear for N hours" stays true), and each threshold after that.
    public static func timelineDates(lastSpokenAt: Date?, now: Date = Date()) -> [Date] {
        guard let last = lastSpokenAt else { return [now] }
        var dates: [Date] = [now]
        let clearEnd = last.addingTimeInterval(gatheringAfter)
        var tick = now
        while true {
            tick = tick.addingTimeInterval(3600)
            guard tick < clearEnd else { break }
            dates.append(tick)
        }
        for offset in [gatheringAfter, buildingAfter, ragingAfter] {
            let date = last.addingTimeInterval(offset)
            if date > now { dates.append(date) }
        }
        return Array(Set(dates)).sorted()
    }
}

import Foundation

/// Who can play which storm (defaults chosen Dec 12, 2026; Franchiz can change
/// them here):
/// - Subscribers: unlimited storms, and Claude writes a storm for whatever
///   they name.
/// - Free players: one library storm a day. Claude storms are for
///   subscribers.
public enum StormAllowance {

    public static let freeLibraryStormsPerDay = 1

    public static func canUseClaude(isSubscribed: Bool) -> Bool {
        isSubscribed
    }

    /// Whether a storm round may start now.
    public static func canPlay(isSubscribed: Bool, lastFreeStormDay: Date?, now: Date = Date(),
                               calendar: Calendar = .current) -> Bool {
        if isSubscribed { return true }
        guard let lastFreeStormDay else { return true }
        return !calendar.isDate(lastFreeStormDay, inSameDayAs: now)
    }

    /// Records a free player's storm for today. Subscribers are not counted.
    public static func recordPlay(_ progress: inout StormProgress, isSubscribed: Bool, now: Date = Date(),
                                  calendar: Calendar = .current) {
        progress.hasPlayedStorm = true
        guard !isSubscribed else { return }
        progress.lastFreeStormDay = calendar.startOfDay(for: now)
    }
}

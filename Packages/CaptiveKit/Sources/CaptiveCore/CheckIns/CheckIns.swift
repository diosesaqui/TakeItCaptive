import Foundation

// MARK: - Morning and evening check-ins

/// The two daily check-ins (analytics `slot`). Raw values are stored and
/// sent to analytics, so never rename one.
public enum CheckInSlot: String, Codable, CaseIterable, Sendable, Hashable {
    /// "Guard the gate": five questions on Home (body, bank account, God's
    /// word, people, tomorrow); each yes is caught and ready to answer.
    case morning
    /// "Review the gate": did any come back, did anything else get in, and
    /// what's still waiting to be answered.
    case evening
}

/// When the check-ins come, and which one Home offers. Pure, so it can be
/// tested anywhere; `CheckInNotificationService` turns it into notifications.
public enum CheckInPlanner {

    /// Notification identifiers ("checkin-morning", "checkin-evening").
    public static let identifierPrefix = "checkin-"
    /// `userInfo` key on a check-in notification; the value is a slot.
    public static let slotKey = "checkIn"

    public static func identifier(for slot: CheckInSlot) -> String {
        identifierPrefix + slot.rawValue
    }

    /// Minutes after midnight. Morning: on the hour they wake. Evening: half
    /// an hour before the hour they sleep (21:30 for 22). If the two would
    /// land within two hours of each other (an unusual waking window), the
    /// evening moves to two hours after the morning.
    public static func minutes(for slot: CheckInSlot, settings: UserSettings) -> Int {
        let morning = clampHour(settings.wakeHour) * 60
        switch slot {
        case .morning:
            return morning
        case .evening:
            var evening = (clampHour(settings.sleepHour) * 60 - 30 + 1440) % 1440
            let gap = (evening - morning + 1440) % 1440
            if gap < 120 {
                evening = (morning + 120) % 1440
            }
            return evening
        }
    }

    /// The check-ins replace the repeated "speak it again" reminders, so
    /// nobody gets both: while they are on, the reminder plan is skipped.
    public static func replacesSpeakReminders(_ settings: UserSettings) -> Bool {
        settings.checkInsEnabled
    }

    /// The check-in Home offers now, if any: the morning one until noon, the
    /// evening one from 5 PM, each until it is done that day.
    public static func suggestedSlot(now: Date, lastMorning: Date?, lastEvening: Date?,
                                     calendar: Calendar = .current) -> CheckInSlot? {
        let hour = calendar.component(.hour, from: now)
        if hour < 12 {
            return isDone(lastMorning, now: now, calendar: calendar) ? nil : .morning
        }
        if hour >= 17 {
            return isDone(lastEvening, now: now, calendar: calendar) ? nil : .evening
        }
        return nil
    }

    /// The slot a check-in notification or link names.
    public static func slot(userInfo: [AnyHashable: Any]) -> CheckInSlot? {
        (userInfo[slotKey] as? String).flatMap(CheckInSlot.init(rawValue:))
    }

    private static func isDone(_ last: Date?, now: Date, calendar: Calendar) -> Bool {
        guard let last else { return false }
        return calendar.isDate(last, inSameDayAs: now)
    }

    private static func clampHour(_ hour: Int) -> Int {
        min(max(hour, 0), 23)
    }
}

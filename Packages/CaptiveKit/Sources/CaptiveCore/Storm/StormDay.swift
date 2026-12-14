import Foundation

/// What opens when someone taps the sky, the widget or a storm notification.
/// A storm belongs to the day it was started: the same day opens it again,
/// and a new day asks what they are facing today instead of bringing back
/// yesterday's declarations.
public enum StormDay {

    public enum Opening: Equatable, Sendable {
        /// No storm played yet.
        case first
        /// Today's storm, the same lines.
        case again(StormScript)
        /// A new day since the last storm: ask for today's.
        case ask(last: StormScript)
    }

    /// `startedAt` is nil for a storm saved before the app kept its time;
    /// that one asks too. Days are the phone's own, in its current time zone.
    public static func opening(last: StormScript?, startedAt: Date?, now: Date = Date(),
                               calendar: Calendar = .current) -> Opening {
        guard let last else { return .first }
        guard let startedAt, calendar.isDate(startedAt, inSameDayAs: now) else { return .ask(last: last) }
        return .again(last)
    }

    /// The start time to keep when `script` is saved. Playing the same script
    /// again ("Speak again" just after midnight) keeps its first start, so
    /// yesterday's storm never becomes today's.
    public static func startedAt(saving script: StormScript, over last: StormScript?, lastStartedAt: Date?,
                                 now: Date = Date()) -> Date? {
        script.id == last?.id ? lastStartedAt : now
    }

    /// How "the same storm as last time" is played on a new day.
    public enum FollowUp: Equatable, Sendable {
        /// Claude writes new lines for the storm's name.
        case claude(stormText: String, fallback: StormCategory)
        /// New lines from the library.
        case library(StormCategory)
    }

    /// The same storm on a new day always gets new declarations.
    public static func followUp(to last: StormScript, canUseClaude: Bool) -> FollowUp {
        if last.source == .claude, canUseClaude {
            return .claude(stormText: last.name, fallback: last.category)
        }
        return .library(last.category)
    }
}

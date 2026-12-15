import Foundation
import CaptiveCore

/// Display text for the sort step. CaptiveCore holds no user-facing text.
///
/// TODO(theology): Franchiz to read the wording of the three choices and
/// their one-line descriptions before release (flagged in the PR).
extension VoiceVerdict {
    /// The choice: "God's voice", "My own", "Not mine".
    var title: String {
        switch self {
        case .god: return String(localized: "God's voice")
        case .mine: return String(localized: "My own")
        case .notMine: return String(localized: "Not mine")
        }
    }

    /// One plain line under the choice. Not a Scripture quote; the verses
    /// behind it are in the tests, from the bundled Bible.
    var detail: String {
        switch self {
        case .god: return String(localized: "True, full of life, and it sounds like the Shepherd.")
        case .mine: return String(localized: "A real feeling or worry to bring to Him.")
        case .notMine: return String(localized: "A lie. It comes to steal, kill or destroy.")
        }
    }

    var symbol: String {
        switch self {
        case .god: return "sun.max.fill"
        case .mine: return "person.fill"
        case .notMine: return "xmark.shield.fill"
        }
    }

    /// The line above the answer, so the answer reads as written for the
    /// verdict.
    var answerLead: String {
        switch self {
        case .god: return String(localized: "You heard His voice. Here's a verse to act on.")
        case .mine: return String(localized: "Your own thought. Bring it to Him and stand on this.")
        case .notMine: return String(localized: "Not yours. Answer it.")
        }
    }
}

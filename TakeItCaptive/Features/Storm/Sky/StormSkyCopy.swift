import Foundation
import CaptiveCore

/// The one line that names the sky (Home's sky capsule; the widget keeps its
/// own copy of these words in its own String Catalog). Never shame copy: the
/// sky only says what it is doing.
enum StormSkyCopy {

    /// "Clear for 14 hours", "Clouds gathering", "Storm building",
    /// "Storm raging", or "Face your first storm".
    static func line(for state: SkyState, clearHoursLeft: Int?) -> String {
        switch state {
        case .firstStorm:
            return String(localized: "Face your first storm",
                          comment: "Home sky line before the player has broken a storm. Tapping it starts a storm round.")
        case .clear:
            let hours = max(1, clearHoursLeft ?? 24)
            return String(localized: "Clear for \(hours) hours",
                          comment: "Home sky line after a storm was broken: whole hours of clear sky left. Plural by hour count.")
        case .gathering:
            return String(localized: "Clouds gathering",
                          comment: "Home sky line, 24 hours after the last storm was broken.")
        case .building:
            return String(localized: "Storm building",
                          comment: "Home sky line, 48 hours after the last storm was broken.")
        case .raging:
            return String(localized: "Storm raging",
                          comment: "Home sky line, 4 days or more after the last storm was broken.")
        }
    }

    /// The SF Symbol beside the line.
    static func symbol(for state: SkyState) -> String {
        switch state {
        case .firstStorm: return "cloud.bolt.fill"
        case .clear: return "sun.max.fill"
        case .gathering: return "cloud.fill"
        case .building: return "cloud.rain.fill"
        case .raging: return "cloud.bolt.rain.fill"
        }
    }
}

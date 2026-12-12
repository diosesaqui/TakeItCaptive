import Foundation

// Storm mode (spec: Claude Doc "Storm mode for Take It Captive").
// The player faces a thought as a storm and breaks it with spoken
// declarations. Everything here is Foundation-only and testable; the app
// target draws the storm.

// MARK: - Category

/// The nine library storms. Raw values are stored (last storm, analytics) and
/// are the keys in `storm_library.json`, so never rename one.
public enum StormCategory: String, Codable, CaseIterable, Sendable, Hashable {
    case fear          // Fear and anxiety
    case health        // Health
    case finances      // Finances
    case family        // Family and children
    case marriage      // Marriage
    case grief         // Grief
    case shame         // Shame
    case loneliness    // Loneliness
    case identity      // Who I am

    /// The library storm closest to an answer's terrain, for a storm started
    /// from the Answer screen when Claude storms are not available.
    public init(terrain: Terrain) {
        switch terrain {
        case .fear, .confusion: self = .fear
        case .sickness: self = .health
        case .lack: self = .finances
        case .condemnation, .lust: self = .shame
        case .rejection, .inadequacy: self = .identity
        case .abandonment: self = .loneliness
        }
    }
}

/// Who wrote a storm's lies and declarations.
public enum StormSource: String, Codable, Sendable, Hashable {
    /// Claude, through the proxy, for the exact storm the player named.
    case claude
    /// The reviewed fallback library on the device.
    case library
}

// MARK: - Pairs and scripts

/// One lie the storm speaks and the declaration that answers it. Never
/// Scripture text: only a reference, looked up in the bundled Bible.
public struct StormPair: Codable, Equatable, Hashable, Sendable {
    /// Library pairs carry an id ("fear-07"); Claude's do not.
    public let id: String?
    /// In the voice of the storm: short, never cruel or graphic.
    public let lie: String
    public let reference: VerseReference
    /// First person, present tense, spoken out loud.
    public let declaration: String

    public init(id: String? = nil, lie: String, reference: VerseReference, declaration: String) {
        self.id = id
        self.lie = lie
        self.reference = reference
        self.declaration = declaration
    }
}

/// A storm ready to play: its name, where it came from and its 4 to 6 pairs.
/// Saved as the player's last storm so a notification or the widget can open
/// straight into it again.
public struct StormScript: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: UUID
    /// "Fear", "Sickness", or the name Claude gave the player's storm.
    public let name: String
    public let category: StormCategory
    public let language: AppLanguage
    public let source: StormSource
    public let pairs: [StormPair]

    public init(id: UUID = UUID(), name: String, category: StormCategory, language: AppLanguage,
                source: StormSource, pairs: [StormPair]) {
        self.id = id
        self.name = name
        self.category = category
        self.language = language
        self.source = source
        self.pairs = pairs
    }
}

/// A pair with its verse looked up, ready for the declaration card.
public struct StormCard: Equatable, Hashable, Sendable, Identifiable {
    public let id: Int
    public let lie: String
    public let declaration: String
    public let reference: VerseReference
    /// From the bundled Bible for the storm's language.
    public let verseText: String
    /// "Isaías 41:10".
    public let referenceDisplay: String
    /// "BSB" or "RV1909".
    public let translation: String

    public init(id: Int, lie: String, declaration: String, reference: VerseReference,
                verseText: String, referenceDisplay: String, translation: String) {
        self.id = id
        self.lie = lie
        self.declaration = declaration
        self.reference = reference
        self.verseText = verseText
        self.referenceDisplay = referenceDisplay
        self.translation = translation
    }
}

// MARK: - Stages

/// The four storm-stage video loops, darkest third. `breaking` is the clear,
/// golden sky after a win.
public enum StormStage: Int, Codable, CaseIterable, Sendable, Comparable {
    case gathering = 1
    case building = 2
    case raging = 3
    case breaking = 4

    public static func < (l: Self, r: Self) -> Bool { l.calmness < r.calmness }

    /// 0 for raging up to 3 for breaking: how calm the sky is.
    public var calmness: Int {
        switch self {
        case .raging: return 0
        case .building: return 1
        case .gathering: return 2
        case .breaking: return 3
        }
    }

    /// The next calmer stage, shown through the cracks a strike opens.
    public var calmer: StormStage {
        switch self {
        case .raging: return .building
        case .building: return .gathering
        case .gathering, .breaking: return .breaking
        }
    }

    /// The stage for a storm intensity from 0 (broken) to 1 (full storm).
    public static func forIntensity(_ intensity: Double) -> StormStage {
        // A hair of tolerance so a round's exact thirds land on the calmer
        // side: 1 - 2/6 is 0.66666666666666674 in floating point, just above
        // 2.0 / 3.0, which would keep a 6-card storm raging a strike too long.
        let tolerance = 1e-9
        if intensity <= 0 { return .breaking }
        if intensity > 2.0 / 3.0 + tolerance { return .raging }
        if intensity > 1.0 / 3.0 + tolerance { return .building }
        return .gathering
    }

    /// Bundled loop names, without extension. The processed HEVC loops go in
    /// `TakeItCaptive/Resources/Storm/` as `storm_stage1_gathering.mov` and so
    /// on (see docs/STORM_ASSETS.md). Missing files fall back to a drawn sky.
    public var videoName: String {
        switch self {
        case .gathering: return "storm_stage1_gathering"
        case .building: return "storm_stage2_building"
        case .raging: return "storm_stage3_raging"
        case .breaking: return "storm_stage4_breaking"
        }
    }

    /// Still image name for the widget and the Home sky when video is off.
    public var stillName: String { "sky_\(videoName)" }
}

// MARK: - Progress

/// Everything Storm mode remembers, as one value. The app keeps it in the
/// App Group's UserDefaults so the widget reads the same `lastSpokenAt`.
/// No thought text lives here.
public struct StormProgress: Codable, Equatable, Sendable {
    /// The last storm won. The sky, the widget and the notifications are all
    /// worked out from this one value.
    public var lastSpokenAt: Date?
    public var stormsWon: Int
    /// Wins on library storms that are not tied to a stored thought. Each
    /// adds one to the Home counter, so every storm broken counts as a
    /// thought taken captive.
    public var uncountedWins: Int
    /// The day (start of day) a free player last used their daily storm.
    public var lastFreeStormDay: Date?
    /// True after the first storm round of any outcome. Storm players get the
    /// storm notifications instead of the daily "speak it again" reminders.
    public var hasPlayedStorm: Bool
    public var bestScore: Int

    public init(lastSpokenAt: Date? = nil, stormsWon: Int = 0, uncountedWins: Int = 0,
                lastFreeStormDay: Date? = nil, hasPlayedStorm: Bool = false, bestScore: Int = 0) {
        self.lastSpokenAt = lastSpokenAt
        self.stormsWon = stormsWon
        self.uncountedWins = uncountedWins
        self.lastFreeStormDay = lastFreeStormDay
        self.hasPlayedStorm = hasPlayedStorm
        self.bestScore = bestScore
    }
}

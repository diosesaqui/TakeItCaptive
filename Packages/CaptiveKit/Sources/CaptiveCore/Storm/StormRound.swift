import Foundation

// MARK: - Loudness

/// How strongly a declaration was spoken. Sets the strike's size, its
/// thunder and haptic, and its points. "Loudness = authority."
public enum LoudnessBand: Int, Codable, CaseIterable, Sendable, Comparable {
    /// The "Declare" tap fallback: still a strike, at minimum size.
    case tap = 0
    /// Steady voice: a normal bolt.
    case steady = 1
    /// Strong voice: a big bolt with thunder.
    case strong = 2
    /// Full-voice declaration: a screen-filling strike, long rumble, biggest haptic.
    case full = 3

    public static func < (l: Self, r: Self) -> Bool { l.rawValue < r.rawValue }

    /// Points multiplier: 1, 2 or 3 by band. The tap fallback scores as steady.
    public var multiplier: Int {
        switch self {
        case .tap, .steady: return 1
        case .strong: return 2
        case .full: return 3
        }
    }

    /// Analytics value.
    public var name: String {
        switch self {
        case .tap: return "tap"
        case .steady: return "steady"
        case .strong: return "strong"
        case .full: return "full"
        }
    }

    /// Where the bands start, in average dBFS (0 is the loudest the mic can
    /// report; a quiet room sits near -60). Starting values only:
    /// TODO(calibrate): set these on a real iPhone, in a quiet room and a
    /// noisy one (spec, "Loudness = authority"). Average level while the
    /// player holds the mic, from `AVAudioEngine` input metering.
    public struct Calibration: Equatable, Sendable {
        public var strongFromDB: Float
        public var fullFromDB: Float

        public init(strongFromDB: Float = -24, fullFromDB: Float = -15) {
            self.strongFromDB = strongFromDB
            self.fullFromDB = fullFromDB
        }

        public static let `default` = Calibration()
    }

    /// The band for a spoken declaration's average level. Anything spoken is
    /// at least steady: the match already proved it was said.
    public static func band(averageDB: Float, calibration: Calibration = .default) -> LoudnessBand {
        if averageDB >= calibration.fullFromDB { return .full }
        if averageDB >= calibration.strongFromDB { return .strong }
        return .steady
    }
}

// MARK: - Rules

/// The round rules from the spec's table. One place, so a tuning change is
/// one edit.
public enum StormRules {
    public static let roundLength: TimeInterval = 60
    public static let pairRange = 4...6
    public static let pointsPerStrike = 100
    /// Seconds left at the win, times 10.
    public static let speedBonusPerSecond = 10
    /// After a win the sky stays clear this long.
    public static let clearSkyDuration: TimeInterval = 24 * 3600
    /// A strike must land within this long of the player finishing a
    /// declaration (spec, "Speech").
    public static let strikeLatencyBudget: TimeInterval = 1.5
}

// MARK: - Round

/// One 60-second round, as pure state. The view model feeds it strikes and
/// the clock; the views draw what it says.
public struct StormRound: Equatable, Sendable {

    public struct Strike: Equatable, Sendable {
        public let cardIndex: Int
        public let band: LoudnessBand
        public let points: Int
        /// Seconds since the round started.
        public let at: TimeInterval
    }

    public enum Outcome: Equatable, Sendable {
        case won(secondsLeft: Int, speedBonus: Int)
        case lost
    }

    public let script: StormScript
    /// The cards in play, in order. A comeback round plays one fewer.
    public let cards: [StormCard]
    /// "A returning player's first storm needs one fewer strike to break."
    public let isComeback: Bool
    public let length: TimeInterval

    public private(set) var strikes: [Strike] = []
    public private(set) var outcome: Outcome?

    /// - Parameter cards: every card of the script, looked up. A comeback
    ///   round drops the last one (never below one card).
    public init(script: StormScript, cards: [StormCard], isComeback: Bool,
                length: TimeInterval = StormRules.roundLength) {
        self.script = script
        let needed = isComeback ? max(1, cards.count - 1) : cards.count
        self.cards = Array(cards.prefix(needed))
        self.isComeback = isComeback
        self.length = length
    }

    public var strikesNeeded: Int { cards.count }

    /// The card to speak now, or nil once every lie is struck.
    public var currentIndex: Int? {
        strikes.count < cards.count ? strikes.count : nil
    }

    public var currentCard: StormCard? {
        currentIndex.map { cards[$0] }
    }

    public var isOver: Bool { outcome != nil }

    /// 1 is the full storm, 0 is broken.
    public var intensity: Double {
        guard strikesNeeded > 0 else { return 0 }
        return 1 - Double(strikes.count) / Double(strikesNeeded)
    }

    public var stage: StormStage { StormStage.forIntensity(intensity) }

    public var strikePoints: Int { strikes.reduce(0) { $0 + $1.points } }

    public var speedBonus: Int {
        if case .won(_, let bonus)? = outcome { return bonus }
        return 0
    }

    public var score: Int { strikePoints + speedBonus }

    public func secondsLeft(elapsed: TimeInterval) -> Int {
        max(0, Int((length - elapsed).rounded(.up)))
    }

    /// Lands a strike on the current lie. Returns nil when the round is over.
    @discardableResult
    public mutating func strike(band: LoudnessBand, elapsed: TimeInterval) -> Strike? {
        guard outcome == nil, let index = currentIndex else { return nil }
        guard elapsed <= length else {
            outcome = .lost
            return nil
        }
        let strike = Strike(cardIndex: index, band: band,
                            points: StormRules.pointsPerStrike * band.multiplier, at: elapsed)
        strikes.append(strike)
        if currentIndex == nil {
            let left = secondsLeft(elapsed: elapsed)
            outcome = .won(secondsLeft: left, speedBonus: left * StormRules.speedBonusPerSecond)
        }
        return strike
    }

    /// The clock ran out. "The storm stays, with a Speak again button and no
    /// penalty."
    public mutating func timeUp() {
        guard outcome == nil else { return }
        outcome = .lost
    }
}

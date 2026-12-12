import SwiftUI
import UIKit
import CaptiveCore

/// One storm round: the 60-second clock, the hold-to-speak attempts, the
/// strikes, and the scene, haptics and sound that answer them. The rules
/// live in `StormRound` (CaptiveCore); this only feeds it and reports.
///
/// Flow: permission (first time only), then "The storm rolls in" (about two
/// seconds), then the clock starts and the lies appear. Hold the mic and
/// speak the card; on release the best transcript so far is checked at
/// once, else the recognizer's final result is awaited for up to 0.7 s, so
/// a strike lands well inside the spec's 1.5 s. "Declare" strikes at the
/// tap band. The last lie struck plays the break (about 2.5 s), then
/// `onFinish`. Time up: the storm stays, then `onFinish` with a loss.
///
/// Analytics: only `.strike(band:)` per strike. The caller records the rest.
@MainActor
final class StormRoundViewModel: ObservableObject {

    enum Phase: Equatable {
        case preparing
        case countIn
        case playing
        case won
        case lost
    }

    /// A short "+200 Strong" that rises by the score after a strike.
    struct PointsPop: Equatable {
        let id: Int
        let points: Int
        let band: LoudnessBand
    }

    @Published private(set) var phase: Phase = .preparing
    @Published private(set) var round: StormRound
    @Published private(set) var startDate: Date?
    @Published private(set) var endDate: Date?
    @Published private(set) var isHolding = false
    /// Waiting for the recognizer's final word after a release.
    @Published private(set) var isResolving = false
    /// A gentle line after a miss ("Say it once more, out loud.").
    @Published private(set) var hint: String?
    /// One line when the mic cannot be used this round.
    @Published private(set) var micNotice: String?
    @Published private(set) var pop: PointsPop?

    let scene: StormScene
    let listener: StormListener

    private let analytics: AnalyticsTracking
    private let onFinish: (StormRoundResult) -> Void
    private let haptics: StormStrikeHaptics
    private let sound: StormSoundscape

    /// Where each lie sits on screen (window coordinates), by card index,
    /// for the bolt to land on.
    private var lieFrames: [Int: CGRect] = [:]
    private var holdStart: Date?
    private var longestHoldMs = 0
    private var reduceMotion: Bool
    private var started = false
    private var finished = false
    private var tornDown = false
    private var clockTask: Task<Void, Never>?
    private var resolveTask: Task<Void, Never>?
    private var hintTask: Task<Void, Never>?
    private var popTask: Task<Void, Never>?
    private var popCount = 0

    /// Seconds the win holds on the breaking sky before the end screen.
    static let winBeat: TimeInterval = 2.5
    /// Seconds a loss holds on the storm before the end screen.
    static let lossBeat: TimeInterval = 1.6
    static let countInLength: TimeInterval = 2
    /// The longest wait for the recognizer's final result after a release.
    static let finalResultWait: TimeInterval = 0.7

    init(script: StormScript, cards: [StormCard], isComeback: Bool,
         analytics: AnalyticsTracking, onFinish: @escaping (StormRoundResult) -> Void) {
        let round = StormRound(script: script, cards: cards, isComeback: isComeback)
        let reduceMotion = UIAccessibility.isReduceMotionEnabled
        self.round = round
        self.analytics = analytics
        self.onFinish = onFinish
        self.reduceMotion = reduceMotion
        self.listener = StormListener(language: script.language)
        self.scene = StormScene(stage: round.stage, reduceMotion: reduceMotion)
        self.haptics = StormStrikeHaptics()
        self.sound = StormSoundscape()
    }

    // MARK: - Derived

    var cards: [StormCard] { round.cards }
    var currentIndex: Int? { round.currentIndex }
    var currentCard: StormCard? { round.currentCard }
    var struckIndices: Set<Int> { Set(round.strikes.map(\.cardIndex)) }
    var liesRevealed: Bool { phase == .playing || phase == .won || phase == .lost }
    var canSpeak: Bool {
        phase == .playing && listener.availability == .ready && !isResolving
    }
    var canDeclare: Bool { phase == .playing && currentCard != nil }

    // MARK: - Life

    /// Runs from the view's `.task`. Asks for permission first, so an alert
    /// never eats into the clock.
    func start() async {
        guard !started else { return }
        started = true
        scene.setThermalState(ProcessInfo.processInfo.thermalState)
        haptics.prepare()

        let canListen = await listener.prepare()
        guard !Task.isCancelled, !tornDown else { return }
        if !canListen {
            micNotice = String(localized: "Speech isn't available right now. Tap Declare to strike.")
        }
        listener.activateSession(recording: canListen)
        sound.startRain(intensity: round.intensity)

        phase = .countIn
        UIAccessibility.post(notification: .announcement, argument: String(localized: "The storm rolls in."))
        try? await Task.sleep(nanoseconds: UInt64(Self.countInLength * 1_000_000_000))
        guard !Task.isCancelled, !tornDown, phase == .countIn else { return }

        phase = .playing
        startDate = Date()
        startClock()
    }

    func setReduceMotion(_ value: Bool) {
        reduceMotion = value
        scene.setReduceMotion(value)
    }

    func thermalStateChanged() {
        scene.setThermalState(ProcessInfo.processInfo.thermalState)
    }

    /// Leaving the foreground ends the attempt in progress. The clock keeps
    /// time from its start date.
    func scenePhaseChanged(isActive: Bool) {
        if isActive {
            scene.setActive(true)
            checkClock()
        } else {
            if isHolding {
                isHolding = false
                holdStart = nil
                listener.cancel()
            }
            scene.setActive(false)
        }
    }

    /// The close button: stop listening, then leave. A storm already broken
    /// (closed during the win beat) still reports its win first, so the
    /// sky, the counter and the stored thought are not lost.
    func close() {
        if phase == .won { finish() }
        tearDown()
    }

    /// Stops everything. Safe to call more than once.
    func tearDown() {
        guard !tornDown else { return }
        tornDown = true
        clockTask?.cancel()
        resolveTask?.cancel()
        hintTask?.cancel()
        popTask?.cancel()
        isHolding = false
        listener.deactivateSession()
        sound.stopAll()
        haptics.stop()
        scene.tearDown()
    }

    /// From each lie's geometry reader.
    func setLieFrame(_ index: Int, _ frame: CGRect) {
        lieFrames[index] = frame
    }

    // MARK: - Clock

    private var elapsed: TimeInterval {
        guard let startDate else { return 0 }
        return Date().timeIntervalSince(startDate)
    }

    private func startClock() {
        clockTask?.cancel()
        clockTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, self.phase == .playing else { return }
                self.checkClock()
                try? await Task.sleep(nanoseconds: 150_000_000)
            }
        }
    }

    private func checkClock() {
        guard phase == .playing, startDate != nil else { return }
        if elapsed >= round.length {
            timeUp()
        }
    }

    // MARK: - Hold to speak

    func pressBegan() {
        guard phase == .playing, !isHolding, !isResolving, let card = currentCard else { return }
        hintTask?.cancel()
        hint = nil
        guard listener.availability == .ready else { return }
        guard listener.begin(expecting: card.declaration) else {
            micNotice = String(localized: "The mic isn't available right now. Tap Declare to strike.")
            Haptics.warning()
            return
        }
        isHolding = true
        holdStart = Date()
        Haptics.selection()
    }

    func pressEnded() {
        guard isHolding else { return }
        isHolding = false
        let heldMs = Int(Date().timeIntervalSince(holdStart ?? Date()) * 1000)
        holdStart = nil
        longestHoldMs = max(longestHoldMs, heldMs)

        let attempt = listener.endAudio()
        guard phase == .playing, let index = round.currentIndex else {
            listener.cancel()
            return
        }
        let declaration = round.cards[index].declaration
        let band = LoudnessBand.band(averageDB: attempt.averageDB)

        if DeclarationMatcher.isMatch(spoken: attempt.transcript, declaration: declaration) {
            listener.cancel()
            land(band: band)
            return
        }

        isResolving = true
        resolveTask?.cancel()
        resolveTask = Task { [weak self] in
            guard let self else { return }
            let heard = await self.listener.awaitFinal(timeout: Self.finalResultWait) { text in
                DeclarationMatcher.isMatch(spoken: text, declaration: declaration)
            }
            self.isResolving = false
            guard !Task.isCancelled, self.phase == .playing, self.round.currentIndex == index else { return }
            if DeclarationMatcher.isMatch(spoken: heard, declaration: declaration) {
                self.land(band: band)
            } else if heldMs < 600 && heard.isEmpty {
                self.showHint(String(localized: "Hold the mic while you speak."))
            } else {
                self.showHint(String(localized: "Say it once more, out loud."))
            }
        }
    }

    /// The "Declare" button and the mic's accessibility action.
    func declareTapped() {
        guard canDeclare else { return }
        if isHolding {
            isHolding = false
            holdStart = nil
        }
        resolveTask?.cancel()
        isResolving = false
        listener.cancel()
        land(band: .tap)
    }

    private func showHint(_ text: String) {
        hint = text
        Haptics.soft()
        UIAccessibility.post(notification: .announcement, argument: text)
        hintTask?.cancel()
        hintTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            guard !Task.isCancelled else { return }
            self?.hint = nil
        }
    }

    // MARK: - Strike

    private func land(band: LoudnessBand) {
        guard phase == .playing, let index = round.currentIndex else { return }
        guard let strike = round.strike(band: band, elapsed: elapsed) else {
            if round.outcome == .lost { timeUp() }
            return
        }
        hintTask?.cancel()
        hint = nil
        analytics.track(.strike(band: band))

        let point = lieFrames[index].map { CGPoint(x: $0.midX, y: $0.midY) }
        scene.strike(atGlobal: point, band: band)
        scene.setIntensity(round.intensity)
        haptics.strike(band)
        sound.thunder(for: band)
        sound.setRainIntensity(round.intensity)
        showPop(points: strike.points, band: band)

        if round.outcome != nil {
            win()
        } else {
            UIAccessibility.post(notification: .announcement, argument: String(localized: "Lie silenced."))
        }
    }

    private func showPop(points: Int, band: LoudnessBand) {
        popCount += 1
        let id = popCount
        pop = PointsPop(id: id, points: points, band: band)
        popTask?.cancel()
        popTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_100_000_000)
            guard !Task.isCancelled, let self, self.pop?.id == id else { return }
            self.pop = nil
        }
    }

    // MARK: - Endings

    private func win() {
        guard phase == .playing else { return }
        phase = .won
        endDate = Date()
        clockTask?.cancel()
        listener.cancel()
        scene.breakStorm()
        sound.stopRain(fade: 1.5)
        sound.sunrise()
        UIAccessibility.post(notification: .announcement, argument: String(localized: "The storm is broken."))
        scheduleFinish(after: Self.winBeat)
    }

    private func timeUp() {
        guard phase == .playing else { return }
        round.timeUp()
        phase = .lost
        endDate = Date()
        clockTask?.cancel()
        resolveTask?.cancel()
        isResolving = false
        isHolding = false
        holdStart = nil
        listener.cancel()
        UIAccessibility.post(notification: .announcement,
                             argument: String(localized: "Time is up. The storm is still talking."))
        scheduleFinish(after: Self.lossBeat)
    }

    private func scheduleFinish(after seconds: TimeInterval) {
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            self?.finish()
        }
    }

    private func finish() {
        guard !finished, !tornDown else { return }
        finished = true
        let won: Bool
        let secondsLeft: Int
        if case .won(let left, _)? = round.outcome {
            won = true
            secondsLeft = left
        } else {
            won = false
            secondsLeft = 0
        }
        let spoken = round.strikes.map { round.cards[$0.cardIndex].declaration }
        let result = StormRoundResult(script: round.script,
                                      won: won,
                                      score: round.score,
                                      strikes: round.strikes.count,
                                      strikesNeeded: round.strikesNeeded,
                                      secondsLeft: secondsLeft,
                                      isComeback: round.isComeback,
                                      spokenDeclarations: spoken,
                                      longestHoldMs: longestHoldMs)
        listener.deactivateSession()
        onFinish(result)
    }
}

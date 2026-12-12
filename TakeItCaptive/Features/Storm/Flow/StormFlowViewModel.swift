import Foundation
import Combine
import CaptiveCore

/// Runs one storm from the tap to the end screen: the safety check, who may
/// play what, writing or picking the storm, the round, and recording a win.
///
/// Defaults (Dec 12, 2026; see `StormAllowance`): free players get one
/// library storm a day and Claude storms are for subscribers. "Speak again"
/// after a lost round is never charged. Every storm broken counts as one
/// thought taken captive: a storm faced from a new answer stores that
/// thought; any other storm adds one to the Home counter.
@MainActor
final class StormFlowViewModel: ObservableObject {

    enum State: Equatable {
        case preparing
        case playing(script: StormScript, cards: [StormCard], isComeback: Bool, round: Int)
        case finished(result: StormRoundResult, cards: [StormCard], showBridgeCard: Bool)
        /// Claude would not write this storm. Offer the library storms.
        case chooseLibraryStorm
        case needsPaywall
        case crisis
    }

    @Published private(set) var state: State = .preparing

    private let launch: StormLaunch
    private let env: AppEnvironment
    /// The new answer this storm came from, stored once when it is broken.
    private var pendingAnswer: Answer?
    private var roundNumber = 0

    init(launch: StormLaunch, env: AppEnvironment) {
        self.launch = launch
        self.env = env
        if case .answer(let answer) = launch.kind {
            pendingAnswer = answer
        }
    }

    var storms: [StormCategory] { StormCategory.allCases }

    func name(of category: StormCategory) -> String {
        env.stormLibrary.name(of: category, language: AppLanguage.current())
    }

    // MARK: - Start

    func prepare() async {
        guard state == .preparing else { return }
        await start(kind: launch.kind, entry: launch.entry, chargeable: true)
    }

    /// A library storm picked after Claude declined.
    func pick(_ category: StormCategory) async {
        state = .preparing
        await start(kind: .library(category), entry: .replay, chargeable: false)
    }

    /// "Speak again" after a lost round: the same storm, no penalty.
    func speakAgain(_ script: StormScript) async {
        state = .preparing
        await start(kind: .replay(script), entry: .replay, chargeable: false)
    }

    private func start(kind: StormLaunch.Kind, entry: StormEntry, chargeable: Bool) async {
        let isSubscribed = await env.subscriptions.isSubscribed
        let progress = env.stormProgress.progress

        if chargeable, !StormAllowance.canPlay(isSubscribed: isSubscribed,
                                               lastFreeStormDay: progress.lastFreeStormDay) {
            env.analytics.track(.stormLimitReached)
            state = .needsPaywall
            return
        }

        let language = AppLanguage.current()
        let recent = env.stormProgress.recentPairIDs
        let outcome: StormOutcome

        switch kind {
        case .answer(let answer):
            // Safety runs first, as for every thought (the capture already
            // screened it; this keeps the rule true for any entry).
            if env.safety.assess(answer.thought) == .crisis {
                state = .crisis
                return
            }
            let category = StormCategory(terrain: answer.terrain)
            if StormAllowance.canUseClaude(isSubscribed: isSubscribed) {
                outcome = await env.stormEngine.storm(
                    for: StormRequest(stormText: answer.thought, language: answer.language, fallbackCategory: category),
                    avoiding: recent)
            } else {
                outcome = env.stormEngine.libraryStorm(category, language: answer.language, avoiding: recent)
            }
        case .lastStorm:
            if let last = env.stormProgress.lastScript {
                outcome = .ready(last)
            } else {
                outcome = env.stormEngine.libraryStorm(defaultCategory(), language: language, avoiding: recent)
            }
        case .library(let category):
            outcome = env.stormEngine.libraryStorm(category, language: language, avoiding: recent)
        case .replay(let script):
            outcome = .ready(script)
        }

        switch outcome {
        case .crisis:
            state = .crisis
        case .declined:
            state = .chooseLibraryStorm
        case .ready(var script):
            var cards = env.stormEngine.cards(for: script)
            if cards.count < StormRules.pairRange.lowerBound,
               case .ready(let fallback) = env.stormEngine.libraryStorm(script.category, language: script.language,
                                                                         avoiding: recent) {
                script = fallback
                cards = env.stormEngine.cards(for: fallback)
            }
            let isComeback = StormSky.isComeback(lastSpokenAt: progress.lastSpokenAt)
            env.stormProgress.saveLastScript(script)
            env.stormProgress.update { value in
                if chargeable {
                    StormAllowance.recordPlay(&value, isSubscribed: isSubscribed)
                } else {
                    value.hasPlayedStorm = true
                }
            }
            env.analytics.track(.stormStarted(source: script.source, category: script.category,
                                              entry: entry, isComeback: isComeback))
            roundNumber += 1
            state = .playing(script: script, cards: cards, isComeback: isComeback, round: roundNumber)
        }
    }

    /// The storm for a player with no last storm: their first onboarding
    /// topic's storm, or Fear.
    private func defaultCategory() -> StormCategory {
        if let topic = env.settings.settings.topics.first {
            return StormCategory(terrain: topic.terrain)
        }
        return .fear
    }

    // MARK: - Finish

    func finish(_ result: StormRoundResult, cards: [StormCard]) async {
        var showBridgeCard = false
        if result.won {
            env.analytics.track(.stormWon(score: result.score, secondsLeft: result.secondsLeft,
                                          strikes: result.strikes, isComeback: result.isComeback))
            var storedAsThought = false
            if let answer = pendingAnswer {
                // The thought is taken captive: stored and counted, exactly as
                // speaking it would.
                if let spoken = try? await env.capture.completeCapture(answer, holdDurationMs: result.longestHoldMs,
                                                                       isOnboarding: false) {
                    showBridgeCard = spoken.showBridgeCard
                    storedAsThought = true
                    pendingAnswer = nil
                }
            }
            let now = Date()
            env.stormProgress.update { value in
                value.lastSpokenAt = now
                value.stormsWon += 1
                value.bestScore = max(value.bestScore, result.score)
                value.hasPlayedStorm = true
                if !storedAsThought { value.uncountedWins += 1 }
            }
        } else {
            env.analytics.track(.stormLost(strikes: result.strikes, strikesNeeded: result.strikesNeeded))
        }
        // Show the end screen first: rescheduling reads storage, StoreKit and
        // the notification center, and must not hold the round on screen.
        state = .finished(result: result, cards: cards, showBridgeCard: showBridgeCard)
        // A win replaces the pending storm notifications; storm players also
        // stop getting the daily reminders.
        await env.rescheduleReminders()
    }
}

//
//  OnboardingFlowView.swift
//  TakeItCaptive
//
//  The onboarding driver, built on SpeakLife's inheritance onboarding
//  (InheritanceOnboardingView, PR #616). One screen at a time, cross-fading.
//  `onFinish` runs only after the paywall; a crisis entry in Act 4 shows the
//  crisis screen and never reaches the paywall.
//

import SwiftUI
import CaptiveCore

struct OnboardingFlowView: View {
    let onFinish: () -> Void

    @EnvironmentObject private var env: AppEnvironment
    @StateObject private var model = OnboardingViewModel()

    init(onFinish: @escaping () -> Void) {
        self.onFinish = onFinish
    }

    var body: some View {
        ZStack {
            screen
                .id(model.step)
                .transition(.opacity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // One canvas under every screen, outside the cross-fade, so the
        // drifting light carries on from screen to screen.
        .premiumBackground(glow: 1)
        .animation(.easeInOut(duration: 0.35), value: model.step)
        .environment(\.colorScheme, .dark)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .onAppear {
            Haptics.prepare()
            model.configure(env)
        }
        // The crisis screen sits over everything. Closing it returns to the
        // Name it screen; the flow never moves on from a crisis entry.
        .fullScreenCover(isPresented: $model.showsCrisis, onDismiss: { model.crisisDismissed() }) {
            // Its own close, so it dismisses this cover rather than the router's.
            CrisisView(closeTitle: CrisisScreenText.close, onClose: { model.showsCrisis = false })
        }
    }

    @ViewBuilder
    private var screen: some View {
        switch model.step {
        case .intro:
            OnboardingIntroScreen(beat: model.introBeat, lines: OnboardingViewModel.introLines) {
                model.tapIntro()
            }

        case .name:
            OnboardingNameScreen(name: $model.name) {
                model.submitName()
            }

        case .topics:
            ChatQuestionView(
                echo: ChatQuestionView.Echo(question: Questions.name, answer: model.displayName),
                reaction: String(localized: "Hi, \(model.displayName). A few quick questions. No need to overthink it."),
                question: Questions.topics,
                options: Topic.allCases.map { ChatQuestionView.Option(id: $0.rawValue, label: $0.displayName) },
                allowsMultiple: true,
                continueTitle: String(localized: "Continue")
            ) { ids in
                model.selectTopics(ids: ids)
            }

        case .hardestTime:
            ChatQuestionView(
                echo: ChatQuestionView.Echo(question: Questions.topics, answer: model.topicsSummary),
                reaction: model.topicsReaction,
                question: Questions.hardestTime,
                options: OnboardingViewModel.HardestTime.allCases.map {
                    ChatQuestionView.Option(id: $0.rawValue, label: $0.label, symbol: $0.symbol)
                }
            ) { ids in
                if let id = ids.first { model.selectHardestTime(id: id) }
            }

        case .response:
            ChatQuestionView(
                echo: ChatQuestionView.Echo(question: Questions.hardestTime, answer: model.resolvedHardestTime.label),
                reaction: model.resolvedHardestTime.reaction,
                question: Questions.response,
                options: OnboardingViewModel.Response.allCases.map {
                    ChatQuestionView.Option(id: $0.rawValue, label: $0.label, symbol: $0.symbol)
                }
            ) { ids in
                if let id = ids.first { model.selectResponse(id: id) }
            }

        case .replay:
            ChatQuestionView(
                echo: ChatQuestionView.Echo(question: Questions.response,
                            answer: (model.response ?? .argue).label),
                reaction: (model.response ?? .argue).reaction,
                question: Questions.replay,
                options: OnboardingViewModel.Replay.allCases.map {
                    ChatQuestionView.Option(id: String($0.rawValue), label: $0.label, symbol: $0.symbol)
                }
            ) { ids in
                if let id = ids.first { model.selectReplay(id: id) }
            }

        case .age:
            ChatQuestionView(
                echo: ChatQuestionView.Echo(question: Questions.replay, answer: model.resolvedReplay.label),
                reaction: model.resolvedReplay.reaction,
                question: Questions.age,
                options: OnboardingViewModel.AgeRange.allCases.map {
                    ChatQuestionView.Option(id: $0.rawValue, label: $0.label)
                }
            ) { ids in
                if let id = ids.first { model.selectAge(id: id) }
            }

        case .costs:
            ChatQuestionView(
                echo: ChatQuestionView.Echo(question: Questions.age, answer: model.resolvedAgeRange.label),
                reaction: String(localized: "Thank you. Fear rarely takes just one thing."),
                question: Questions.costs,
                options: OnboardingViewModel.Cost.allCases.map {
                    ChatQuestionView.Option(id: $0.rawValue, label: $0.label)
                },
                allowsMultiple: true,
                continueTitle: String(localized: "Continue")
            ) { ids in
                model.selectCosts(ids: ids)
            }

        case .reviewing:
            ReviewingView(
                echo: ChatQuestionView.Echo(question: Questions.costs, answer: model.costsEcho),
                reaction: String(localized: "That's a lot of life to hand to one thought."),
                summary: model.reviewSummary,
                closingLine: String(localized: "I can help with that, \(model.displayName).")
            ) {
                model.advance(from: .reviewing)
            }

        case .badNews:
            OnboardingBadNewsScreen(hours: model.hoursPerDay,
                                    days: model.daysPerYear,
                                    years: model.yearsOfLife,
                                    yearsFractionDigits: model.yearsFractionDigits,
                                    yearsText: model.yearsOfLifeText,
                                    yearsAhead: model.yearsAhead,
                                    costsLine: model.costsLine) {
                model.advance(from: .badNews)
            }

        case .whyStuck:
            OnboardingWhyScreen {
                model.advance(from: .whyStuck)
            }

        case .howJesusAnswered:
            OnboardingWildernessScreen {
                model.advance(from: .howJesusAnswered)
            }

        case .storm:
            OnboardingStormScreen {
                model.advance(from: .storm)
            }

        case .yourTurn:
            OnboardingYourTurnScreen {
                model.advance(from: .yourTurn)
            }

        case .goodNews:
            OnboardingGoodNewsScreen(hours: model.hoursPerDay,
                                     days: model.daysPerYear,
                                     years: model.yearsOfLife,
                                     yearsFractionDigits: model.yearsFractionDigits,
                                     yearsText: model.yearsOfLifeText,
                                     costsList: model.costsList) {
                model.advance(from: .goodNews)
            }

        case .promise:
            OnboardingPromiseScreen {
                model.advance(from: .promise)
            }

        case .nameIt:
            OnboardingNameItScreen(model: model)

        case .beatIt:
            OnboardingBeatItScreen(model: model)

        case .reminder:
            OnboardingReminderScreen(model: model)

        case .paywall:
            PaywallView(placement: .onboarding) {
                model.finish()
                onFinish()
            }
        }
    }
}

/// The chat questions, each asked once and echoed on the next screen, so
/// the two always read the same.
private enum Questions {
    static var name: String { String(localized: "First, what's your name?") }
    static var topics: String { String(localized: "What thought keeps coming back?") }
    static var hardestTime: String { String(localized: "When does it hit hardest?") }
    static var response: String { String(localized: "What do you usually do with it?") }
    static var replay: String { String(localized: "About how long does it replay each day?") }
    static var age: String { String(localized: "How old are you?") }
    static var costs: String { String(localized: "What is it costing you?") }
}

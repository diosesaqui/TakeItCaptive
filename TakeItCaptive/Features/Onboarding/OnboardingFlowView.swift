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
                echo: ChatQuestionView.Echo(question: "First, what's your name?", answer: model.displayName),
                reaction: "Hi, \(model.displayName). A few quick questions. No need to overthink it.",
                question: "What thought keeps coming back?",
                options: Topic.allCases.map { ChatQuestionView.Option(id: $0.rawValue, label: $0.displayName) },
                allowsMultiple: true
            ) { ids in
                model.selectTopics(ids: ids)
            }

        case .hardestTime:
            ChatQuestionView(
                echo: ChatQuestionView.Echo(question: "What thought keeps coming back?", answer: model.topicsSummary),
                reaction: model.topicsReaction,
                question: "When does it hit hardest?",
                options: OnboardingViewModel.HardestTime.allCases.map {
                    ChatQuestionView.Option(id: $0.rawValue, label: $0.label, symbol: $0.symbol)
                }
            ) { ids in
                if let id = ids.first { model.selectHardestTime(id: id) }
            }

        case .response:
            ChatQuestionView(
                echo: ChatQuestionView.Echo(question: "When does it hit hardest?", answer: model.resolvedHardestTime.label),
                reaction: model.resolvedHardestTime.reaction,
                question: "What do you usually do with it?",
                options: OnboardingViewModel.Response.allCases.map {
                    ChatQuestionView.Option(id: $0.rawValue, label: $0.label, symbol: $0.symbol)
                }
            ) { ids in
                if let id = ids.first { model.selectResponse(id: id) }
            }

        case .replay:
            ChatQuestionView(
                echo: ChatQuestionView.Echo(question: "What do you usually do with it?",
                            answer: (model.response ?? .argue).label),
                reaction: (model.response ?? .argue).reaction,
                question: "About how long does it replay each day?",
                options: OnboardingViewModel.Replay.allCases.map {
                    ChatQuestionView.Option(id: String($0.rawValue), label: $0.label, symbol: "clock.fill")
                }
            ) { ids in
                if let id = ids.first { model.selectReplay(id: id) }
            }

        case .reviewing:
            ReviewingView(
                echo: ChatQuestionView.Echo(question: "About how long does it replay each day?", answer: model.resolvedReplay.label),
                reaction: "That's a lot of time spent with one thought.",
                summary: model.reviewSummary,
                closingLine: "I can help with that, \(model.displayName)."
            ) {
                model.advance(from: .reviewing)
            }

        case .badNews:
            OnboardingBadNewsScreen(replayPhrase: model.resolvedReplay.phrase, days: model.daysPerYear) {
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
            OnboardingGoodNewsScreen(days: model.daysPerYear) {
                model.advance(from: .goodNews)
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

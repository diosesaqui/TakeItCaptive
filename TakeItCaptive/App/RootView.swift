import SwiftUI
import CaptiveCore

/// Onboarding until it is finished, then one NavigationStack rooted at Home.
/// The crisis screen and the paywall are full-screen covers over everything,
/// onboarding included.
struct RootView: View {

    @EnvironmentObject private var env: AppEnvironment
    @EnvironmentObject private var router: AppRouter

    /// `env.settings` is held as `SettingsStoring`, so its publisher is not
    /// visible here. This flag is the one this view observes: nil means "read
    /// the stored setting", and it is set when onboarding finishes.
    @State private var onboardingFinished: Bool?

    private var hasCompletedOnboarding: Bool {
        onboardingFinished ?? env.settings.settings.hasCompletedOnboarding
    }

    var body: some View {
        ZStack {
            if hasCompletedOnboarding {
                mainStack
                    .transition(.opacity)
            } else {
                OnboardingFlowView(onFinish: { finishOnboarding() })
                    .transition(.opacity)
            }
        }
        // One navy canvas under everything, so a push, a pop or the
        // onboarding hand-off never flashes the system background between
        // screens. Each screen still draws its own `.premiumBackground()`.
        .premiumBackground(glow: 0.4)
        .fullScreenCover(item: $router.cover) { cover in
            Group {
                switch cover {
                case .crisis:
                    CrisisView()
                case .paywall(let placement):
                    PaywallView(placement: placement, onFinish: {
                        router.cover = nil
                        Task { @MainActor in await env.rescheduleReminders() }
                    })
                case .storm(let launch):
                    StormFlowView(launch: launch, env: env)
                case .quickCatch(let entry):
                    QuickCatchView(entry: entry, env: env)
                }
            }
            // Both screens read these; hand them to the cover explicitly so
            // a presentation never starts without them.
            .environmentObject(env)
            .environmentObject(router)
        }
        // The widget's link: takeitcaptive://storm?from=widget
        .onOpenURL { url in
            // Quick Catch: takeitcaptive://catch?from=widget|control
            if let catchEntry = QuickCatchLink.entry(for: url) {
                guard hasCompletedOnboarding else { return }
                router.cover = .quickCatch(catchEntry)
                return
            }
            guard let entry = StormDeepLink.entry(for: url) else { return }
            if entry == .widget {
                env.analytics.track(.widgetTapped(sky: env.stormProgress.skyState.name))
            }
            guard hasCompletedOnboarding else { return }
            router.startStorm(StormLaunch(kind: .lastStorm, entry: entry))
        }
    }

    @MainActor
    private var mainStack: some View {
        NavigationStack(path: $router.path) {
            HomeView(env: env)
                .navigationDestination(for: AppRouter.Route.self) { route in
                    destination(for: route)
                }
        }
        .tint(Theme.Colors.gold)
    }

    @MainActor @ViewBuilder
    private func destination(for route: AppRouter.Route) -> some View {
        switch route {
        case .sort(let box):
            SortView(thought: box.thought, inputMethod: box.inputMethod, inboxItemID: box.inboxItemID, env: env)
        case .answer(let box):
            AnswerView(answer: box.answer)
        case .speakNew(let box):
            SpeakItView(mode: .new(box.answer), env: env)
        case .speakAgain(let id):
            SpeakItView(mode: .again(id), env: env)
        case .captured(let box):
            CapturedView(result: box.result)
        case .history:
            HistoryView(env: env)
        case .inbox:
            InboxView(env: env)
        case .checkIn(let slot):
            CheckInView(slot: slot, env: env)
        case .settings:
            SettingsView()
        case .howJesusAnswered:
            HowJesusAnsweredView()
        }
    }

    @MainActor
    private func finishOnboarding() {
        // Onboarding stores this itself; setting it again is harmless and
        // makes sure Home is never followed by onboarding on the next launch.
        if !env.settings.settings.hasCompletedOnboarding {
            env.settings.update { $0.hasCompletedOnboarding = true }
        }
        router.popToRoot()
        withAnimation(.easeInOut(duration: 0.35)) {
            onboardingFinished = true
        }
    }
}

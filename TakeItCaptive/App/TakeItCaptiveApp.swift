import SwiftUI
import CaptiveCore

@main
struct TakeItCaptiveApp: App {

    @StateObject private var env: AppEnvironment
    @StateObject private var router: AppRouter
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let env = AppEnvironment()
        let router = AppRouter()
        _env = StateObject(wrappedValue: env)
        _router = StateObject(wrappedValue: router)

        NotificationDelegate.shared.install()
        // The delegate tracks reminder_opened itself, once per tap.
        NotificationDelegate.shared.analytics = env.analytics
        NotificationDelegate.shared.onOpenReminder = { thoughtID in
            Task { @MainActor in
                router.openReminder(thoughtID: thoughtID)
            }
        }
        // A storm notification opens the storm flow (it asks first on a new day).
        // The delegate tracks storm_notification_opened itself.
        // A check-in notification opens its screen (once onboarding is done).
        NotificationDelegate.shared.onOpenCheckIn = { slot in
            Task { @MainActor in
                guard env.settings.settings.hasCompletedOnboarding else { return }
                router.openCheckIn(slot)
            }
        }
        NotificationDelegate.shared.onOpenStorm = { _ in
            Task { @MainActor in
                guard env.settings.settings.hasCompletedOnboarding else { return }
                router.startStorm(StormLaunch(kind: .lastStorm, entry: .notification))
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(env)
                .environmentObject(router)
                .preferredColorScheme(.dark)
                .task { await env.launch() }
                .onChange(of: scenePhase, initial: true) { _, phase in
                    env.scenePhaseChanged(to: phase)
                }
        }
    }
}

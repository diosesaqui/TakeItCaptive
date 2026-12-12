import SwiftUI
import CaptiveCore

@main
struct TakeItCaptiveApp: App {

    @StateObject private var env: AppEnvironment
    @StateObject private var router: AppRouter

    init() {
        let env = AppEnvironment()
        let router = AppRouter()
        _env = StateObject(wrappedValue: env)
        _router = StateObject(wrappedValue: router)

        NotificationDelegate.shared.install()
        let analytics = env.analytics
        NotificationDelegate.shared.onOpenReminder = { thoughtID in
            Task { @MainActor in
                // TODO(analytics): drop this if NotificationDelegate tracks
                // reminder_opened itself, so it is not counted twice.
                analytics.track(.reminderOpened)
                router.openReminder(thoughtID: thoughtID)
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
        }
    }
}

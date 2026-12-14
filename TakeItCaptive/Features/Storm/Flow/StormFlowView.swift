import SwiftUI
import CaptiveCore

/// The full-screen storm: preparing, the round, the end screen. Shown by
/// `RootView` for `AppRouter.Cover.storm`.
struct StormFlowView: View {

    @EnvironmentObject private var router: AppRouter
    @StateObject private var model: StormFlowViewModel
    private let env: AppEnvironment

    @MainActor
    init(launch: StormLaunch, env: AppEnvironment) {
        self.env = env
        _model = StateObject(wrappedValue: StormFlowViewModel(launch: launch, env: env))
    }

    var body: some View {
        ZStack {
            Theme.Colors.nightDeep.ignoresSafeArea()
            content
        }
        .preferredColorScheme(.dark)
        .task { await model.prepare() }
        .onChange(of: model.state) { _, state in
            switch state {
            case .crisis:
                router.showCrisis()
            case .needsPaywall:
                router.showPaywall(.storm)
            default:
                break
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .preparing, .crisis, .needsPaywall:
            preparing
        case let .playing(script, cards, isComeback, round):
            StormRoundView(script: script, cards: cards, isComeback: isComeback, env: env,
                           onFinish: { result in
                               Task { @MainActor in await model.finish(result, cards: cards) }
                           },
                           onClose: { close() })
                .id(round)
        case let .finished(result, cards, showBridgeCard):
            StormEndView(result: result, cards: cards, showBridgeCard: showBridgeCard,
                         onSpeakAgain: {
                             Task { @MainActor in await model.speakAgain(result.script) }
                         },
                         onDone: { close(storedThought: result.won) })
        case let .askToday(last, canName):
            StormTodayView(storms: model.storms, name: { model.name(of: $0) }, lastName: lastName(last),
                           canName: canName,
                           onPick: { category in Task { @MainActor in await model.pickToday(category) } },
                           onName: { text in Task { @MainActor in await model.nameToday(text) } },
                           onSameAsLast: { Task { @MainActor in await model.sameAsLast(last) } },
                           onClose: { close() })
        case .chooseLibraryStorm:
            chooser
        }
    }

    /// A library storm's name follows the phone's language; Claude's is kept.
    private func lastName(_ last: StormScript) -> String {
        last.source == .library ? model.name(of: last.category) : last.name
    }

    private var preparing: some View {
        VStack(spacing: Theme.Space.m) {
            ProgressView()
                .tint(Theme.Colors.gold)
            Text("The storm is rolling in\u{2026}")
                .themeText(.callout)
                .foregroundColor(Theme.Colors.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    /// Claude would not write this storm: offer the library storms instead.
    private var chooser: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                Text("Pick a storm to speak to")
                    .themeText(.title)
                    .foregroundColor(Theme.Colors.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text("We can't write a storm for that one, but these are ready.")
                    .themeText(.body)
                    .foregroundColor(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(model.storms, id: \.self) { category in
                    GlassButton(title: model.name(of: category), systemImage: "cloud.bolt.fill") {
                        Task { @MainActor in await model.pick(category) }
                    }
                }
                QuietButton(title: String(localized: "Not now")) { close() }
                    .padding(.top, Theme.Space.s)
            }
            .padding(Theme.Space.screen)
        }
    }

    private func close(storedThought: Bool = false) {
        router.cover = nil
        // A storm faced from a new answer stored that thought; go back to
        // Home so it is not spoken and stored a second time.
        if storedThought { router.popToRoot() }
    }
}

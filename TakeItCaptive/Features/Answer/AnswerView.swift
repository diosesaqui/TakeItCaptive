import SwiftUI
import CaptiveCore

/// The answer: the thought small and dim, then its three parts in order,
/// each under a small gold eyebrow with a hairline between them.
/// Name it (the rebuke), Answer it (the verse in serif with its reference
/// and translation in a small caption), Beat it (the declaration, the gold
/// emphasis). "Speak it" is pinned to the bottom with `.pinnedActions`, so
/// the declaration always scrolls clear of it. Each part rises in after the
/// one before it.
///
/// Display only, so it needs no view model.
struct AnswerView: View {

    let answer: Answer

    @EnvironmentObject private var router: AppRouter

    @State private var appeared = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                thought
                    .themeAppear(appeared)

                AnswerParts(answer: answer, size: .large, appeared: appeared)
                    .padding(.top, Theme.Space.xxl)
            }
            .padding(.horizontal, Theme.Space.screen)
            .padding(.top, Theme.Space.l)
            .padding(.bottom, Theme.Space.xxl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .pinnedActions {
            VStack(spacing: Theme.Space.s) {
                GoldButton(title: String(localized: "Speak it")) {
                    router.push(.speakNew(AnswerBox(answer: answer)))
                }
                .accessibilityHint(Text("Opens the mic so you can speak the rebuke, then the declaration, out loud."))

                // Storm mode: this thought becomes the storm.
                GlassButton(title: String(localized: "Face it as a storm"), systemImage: "cloud.bolt.fill") {
                    router.startStorm(StormLaunch(kind: .answer(answer), entry: .answer))
                }
                .accessibilityHint(Text("Turns this thought into a storm you break by speaking declarations out loud."))
            }
            .themeAppear(appeared, delay: 0.7)
        }
        .premiumBackground(glow: 0.5)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .onAppear { appeared = true }
    }

    // MARK: - Sections

    private var thought: some View {
        Text("\u{201C}\(answer.thought)\u{201D}")
            .themeText(.callout)
            .foregroundColor(Theme.Colors.thought)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel("Your thought: \(answer.thought)")
    }
}

import SwiftUI
import CaptiveCore

/// The answer: the thought small and dim, then its three parts in order.
/// Name it (the rebuke), Answer it (the verse in large serif with its
/// reference and translation in a small tracked caption), Beat it (the
/// declaration in gold). "Speak it" is pinned to the bottom. Each part rises
/// in after the one before it.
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
        .safeAreaInset(edge: .bottom) {
            GoldButton(title: String(localized: "Speak it")) {
                router.push(.speakNew(AnswerBox(answer: answer)))
            }
            .accessibilityHint(Text("Opens the mic so you can speak the rebuke, then the declaration, out loud."))
            .padding(.horizontal, Theme.Space.screen)
            .padding(.top, Theme.Space.l)
            .padding(.bottom, Theme.Space.xs)
            .background {
                // Content fades out under the button instead of meeting a hard edge.
                LinearGradient(colors: [Theme.Colors.nightDeep.opacity(0),
                                        Theme.Colors.nightDeep.opacity(0.92)],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea(edges: .bottom)
                    .allowsHitTesting(false)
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

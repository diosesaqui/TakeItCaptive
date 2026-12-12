import SwiftUI
import CaptiveCore

/// The answer: the thought small and dim, then "It is written" over the verse
/// in large serif with plenty of air, its reference and translation in a
/// small tracked caption, then the declaration in gold, and "Speak it" pinned
/// to the bottom. Each part rises in after the one before it.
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

                verse
                    .padding(.top, Theme.Space.xxl)
                    .themeAppear(appeared, delay: 0.2)

                declaration
                    .padding(.top, Theme.Space.xxl)
                    .themeAppear(appeared, delay: 0.5)
            }
            .padding(.horizontal, Theme.Space.screen)
            .padding(.top, Theme.Space.l)
            .padding(.bottom, Theme.Space.xxl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .safeAreaInset(edge: .bottom) {
            GoldButton(title: "Speak it") {
                router.push(.speakNew(AnswerBox(answer: answer)))
            }
            .accessibilityHint("Opens the mic so you can speak the declaration out loud.")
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

    private var verse: some View {
        VStack(alignment: .leading, spacing: 0) {
            ThemeEyebrow("It is written")
                .accessibilityAddTraits(.isHeader)

            Text(answer.pair.verseText)
                .themeText(.verseLarge)
                .foregroundColor(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Theme.Space.m)

            Text("\(answer.pair.verseReference)  ·  \(answer.pair.translation)")
                .themeText(.eyebrow)
                .foregroundColor(Theme.Colors.muted)
                .padding(.top, Theme.Space.m)
                .accessibilityLabel("\(answer.pair.verseReference), \(answer.pair.translation)")
        }
        .accessibilityElement(children: .combine)
    }

    private var declaration: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            ThemeEyebrow("Declare it")
                .accessibilityAddTraits(.isHeader)

            Text(answer.declaration)
                .themeText(.declaration)
                .foregroundStyle(Theme.Gradients.goldText)
                .shadow(color: Theme.Colors.gold.opacity(0.22), radius: 14)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

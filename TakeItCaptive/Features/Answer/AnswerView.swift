import SwiftUI
import CaptiveCore

/// The answer: the thought small and dim, the verse in large serif with its
/// reference and translation beneath, "It is written", the declaration in
/// gold, and "Speak it" pinned to the bottom.
///
/// Display only, so it needs no view model.
struct AnswerView: View {

    let answer: Answer

    @EnvironmentObject private var router: AppRouter
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var showVerse = false
    @State private var showDeclaration = false

    var body: some View {
        ZStack {
            Theme.Colors.night.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    thought
                    verse
                    declaration
                }
                .padding(.horizontal, 28)
                .padding(.top, 12)
                .padding(.bottom, 32)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .safeAreaInset(edge: .bottom) {
            GoldButton(title: "Speak it") {
                router.push(.speakNew(AnswerBox(answer: answer)))
            }
            .accessibilityHint("Opens the mic so you can speak the declaration out loud.")
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 16)
            .background(Theme.Colors.night.opacity(0.96).ignoresSafeArea(edges: .bottom))
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .onAppear(perform: reveal)
    }

    // MARK: - Sections

    private var thought: some View {
        Text("\u{201C}\(answer.thought)\u{201D}")
            .font(Theme.Fonts.ui(15))
            .foregroundColor(Theme.Colors.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel("Your thought: \(answer.thought)")
    }

    private var verse: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("It is written")
                .font(Theme.Fonts.ui(13, weight: .semibold))
                .textCase(.uppercase)
                .tracking(1.6)
                .foregroundColor(Theme.Colors.goldText)
                .accessibilityAddTraits(.isHeader)

            Text(answer.pair.verseText)
                .font(Theme.Fonts.verse(30))
                .foregroundColor(Theme.Colors.textPrimary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            Text("\(answer.pair.verseReference) · \(answer.pair.translation)")
                .font(Theme.Fonts.ui(13))
                .foregroundColor(Theme.Colors.textSecondary)
                .accessibilityLabel("\(answer.pair.verseReference), \(answer.pair.translation)")
        }
        .opacity(showVerse ? 1 : 0)
        .offset(y: showVerse || reduceMotion ? 0 : 8)
        .accessibilityElement(children: .combine)
    }

    private var declaration: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Declare it")
                .font(Theme.Fonts.ui(13, weight: .semibold))
                .textCase(.uppercase)
                .tracking(1.6)
                .foregroundColor(Theme.Colors.goldText)
                .accessibilityAddTraits(.isHeader)

            Text(answer.declaration)
                .font(Theme.Fonts.declaration(22))
                .foregroundColor(Theme.Colors.gold)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .opacity(showDeclaration ? 1 : 0)
        .offset(y: showDeclaration || reduceMotion ? 0 : 8)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Motion

    private func reveal() {
        guard !showVerse else { return }
        if reduceMotion {
            showVerse = true
            showDeclaration = true
            return
        }
        withAnimation(.easeOut(duration: 0.5)) { showVerse = true }
        withAnimation(.easeOut(duration: 0.5).delay(0.45)) { showDeclaration = true }
    }
}

import SwiftUI
import CaptiveCore

/// The saved version of onboarding screens 9 to 12 (spec, "Onboarding", Act 3),
/// reachable from Settings so the method can be reread at any time:
/// why it happens (Romans 12:2), how Jesus answered (Matthew 4:1-11), He spoke
/// to the storm (Mark 4:39), and your turn (2 Corinthians 10:5).
///
/// Static content, no services, so it has no view model.
struct HowJesusAnsweredView: View {
    /// The verses, read once from the bundled Bible in the app's language.
    private let content = HowJesusAnsweredContent()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.xxxl) {
                whyItHappens
                howJesusAnswered
                spokeToTheStorm
                yourTurn
            }
            .padding(.horizontal, Theme.Space.screen)
            .padding(.top, Theme.Space.xl)
            .padding(.bottom, Theme.Space.xxxl)
        }
        .premiumBackground(glow: 0.4)
        .navigationTitle("How Jesus answered")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("How Jesus answered")
                    .themeText(.button)
                    .foregroundColor(Theme.Colors.textPrimary)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .preferredColorScheme(.dark)
    }

    // MARK: - Sections

    private var whyItHappens: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            sectionHeader(eyebrow: String(localized: "Why it happens"),
                          title: String(localized: "A mind that isn't renewed keeps agreeing"))
            verseBlock(content.romans12_2)
            bodyText(HowJesusAnsweredContent.whyItHappensLine)
        }
    }

    private var howJesusAnswered: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            sectionHeader(eyebrow: ScriptureRef.passageDisplay(book: "MAT", chapter: 4, from: 1, to: 11),
                          title: String(localized: "How Jesus answered"))
            bodyText(HowJesusAnsweredContent.wildernessIntro)
            VStack(spacing: Theme.Space.m) {
                ForEach(content.temptations) { card in
                    temptationCard(card)
                }
            }
            bodyText(HowJesusAnsweredContent.wildernessOutro)
        }
    }

    private var spokeToTheStorm: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            sectionHeader(eyebrow: content.mark4_39.referenceDisplay,
                          title: String(localized: "He spoke to the storm"))
            verseBlock(content.mark4_39)
            bodyText(HowJesusAnsweredContent.stormLine)
        }
    }

    private var yourTurn: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            sectionHeader(eyebrow: String(localized: "Your turn"),
                          title: String(localized: "Take every thought captive"))
            verseBlock(content.corinthians10_5)

            VStack(alignment: .leading, spacing: Theme.Space.m) {
                Text(HowJesusAnsweredContent.method)
                    .themeText(.declaration)
                    .foregroundStyle(Theme.Gradients.goldText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)

                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(HowJesusAnsweredContent.methodSteps.enumerated()), id: \.element.id) { index, step in
                        if index > 0 {
                            Rectangle()
                                .fill(Theme.Colors.hairline)
                                .frame(height: 1)
                                .accessibilityHidden(true)
                        }
                        methodStepRow(number: index + 1, step: step)
                    }
                }
                .padding(.horizontal, Theme.Space.card)
                .padding(.vertical, Theme.Space.xs)
                .premiumGlass(cornerRadius: Theme.Radius.large)
            }

            Text(HowJesusAnsweredContent.closingLine)
                .themeText(.verseLarge)
                .foregroundColor(Theme.Colors.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(.top, Theme.Space.l)

            CaptiveMark(revealed: true, glow: true, haptic: false)
                .frame(width: 56, height: 56)
                .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Building blocks

    private func sectionHeader(eyebrow: String, title: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            ThemeEyebrow(eyebrow)
            Text(title)
                .themeText(.title)
                .foregroundColor(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func bodyText(_ text: String) -> some View {
        Text(text)
            .themeText(.body)
            .foregroundColor(Theme.Colors.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// A verse standing on its own: a gold rule, the verse in Playfair, the
    /// reference under it.
    private func verseBlock(_ verse: BundledVerse) -> some View {
        HStack(alignment: .top, spacing: Theme.Space.m) {
            Capsule()
                .fill(Theme.Gradients.goldText)
                .frame(width: 2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                Text(verse.text)
                    .themeText(.verseLarge)
                    .foregroundColor(Theme.Colors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                referenceText(verse)
            }
        }
        .padding(.vertical, Theme.Space.xxs)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    private func referenceText(_ verse: BundledVerse) -> some View {
        Text(verse.citation)
            .themeText(.caption)
            .foregroundColor(Theme.Colors.goldText)
    }

    private func temptationCard(_ card: HowJesusAnsweredContent.Temptation) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            Text("\(card.number) of \(HowJesusAnsweredContent.temptationCount) \u{00B7} The thought")
                .themeText(.eyebrow)
                .foregroundColor(Theme.Colors.thought)
            Text(card.thought)
                .italic()
                .themeText(.body)
                .foregroundColor(Theme.Colors.thought)
                .fixedSize(horizontal: false, vertical: true)

            Rectangle()
                .fill(LinearGradient(colors: [Theme.Colors.gold.opacity(0.5), Theme.Colors.gold.opacity(0)],
                                     startPoint: .leading, endPoint: .trailing))
                .frame(height: 1)
                .padding(.vertical, Theme.Space.xs)
                .accessibilityHidden(true)

            ThemeEyebrow(String(localized: "It is written"))
            Text(card.answer.text)
                .themeText(.verse)
                .foregroundColor(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            referenceText(card.answer)
        }
        .padding(Theme.Space.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .premiumGlass(cornerRadius: Theme.Radius.large)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Temptation \(card.number) of \(HowJesusAnsweredContent.temptationCount). The thought: \(card.thought). Jesus answered: \(card.answer.text) \(card.answer.referenceDisplay)."))
    }

    private func methodStepRow(number: Int, step: HowJesusAnsweredContent.MethodStep) -> some View {
        HStack(alignment: .top, spacing: Theme.Space.s) {
            Text(number.formatted())
                .themeText(.callout)
                .foregroundColor(Theme.Colors.ink)
                .frame(width: 26, height: 26)
                .background(Circle().fill(Theme.Gradients.goldFill))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(step.title)
                    .themeText(.bodyEmphasis)
                    .foregroundColor(Theme.Colors.textPrimary)
                Text(step.detail)
                    .themeText(.body)
                    .foregroundColor(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, Theme.Space.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Content

/// Copy for this page, from the String Catalog. Lines come from the spec's
/// onboarding screens 9 to 12 so this page and onboarding say the same thing.
///
/// Every verse is read from the bundled public-domain Bible in the app's
/// language (Berean Standard Bible / Reina-Valera 1909) through
/// `BundledVerse`, with the reference in that language.
struct HowJesusAnsweredContent {
    struct Temptation: Identifiable, Equatable {
        let number: Int
        /// The thought, retold in plain words (not a Scripture quote).
        let thought: String
        let answer: BundledVerse
        var id: Int { number }
    }

    struct MethodStep: Identifiable, Equatable {
        let title: String
        let detail: String
        var id: String { title }
    }

    static let temptationCount = 3

    let romans12_2 = BundledVerse(ScriptureRef.romans12v2)
    let mark4_39 = BundledVerse(ScriptureRef.mark4v39)
    let corinthians10_5 = BundledVerse(ScriptureRef.corinthians2v10v5)

    let temptations: [Temptation] = [
        Temptation(
            number: 1,
            thought: String(localized: "You're hungry and alone out here. If You really are the Son of God, take care of Yourself. Turn these stones into bread."),
            answer: BundledVerse(ScriptureRef.matthew4v4)
        ),
        Temptation(
            number: 2,
            thought: String(localized: "Prove that God is really with You. Throw Yourself down and make Him catch You."),
            answer: BundledVerse(ScriptureRef.matthew4v7)
        ),
        Temptation(
            number: 3,
            thought: String(localized: "All of this can be Yours, right now, the easy way. Just bow down to me."),
            answer: BundledVerse(ScriptureRef.matthew4v10)
        ),
    ]

    static var whyItHappensLine: String {
        String(localized: "You can be saved, forgiven, and still stuck, because a mind that isn't renewed keeps agreeing with the lie.")
    }

    static var wildernessIntro: String {
        String(localized: "In the wilderness, Satan came with thoughts. Jesus didn't argue with them or ignore them. He answered each one: \u{201C}It is written.\u{201D}")
    }

    static var wildernessOutro: String {
        String(localized: "Three thoughts, three answers. Then the devil left Him.")
    }

    static var stormLine: String {
        String(localized: "He didn't worry about the storm. He spoke to it.")
    }

    static var method: String {
        String(localized: "Name it. Answer it. Beat it.")
    }

    static var methodSteps: [MethodStep] {
        [
            MethodStep(title: String(localized: "Name it."), detail: String(localized: "Call the thought what it is.")),
            MethodStep(title: String(localized: "Answer it."), detail: String(localized: "Answer it with what God says.")),
            MethodStep(title: String(localized: "Beat it."), detail: String(localized: "Speak the answer out loud.")),
        ]
    }

    static var closingLine: String {
        String(localized: "Every thought you don't answer, you agree with.")
    }
}

#Preview {
    NavigationStack {
        HowJesusAnsweredView()
    }
}

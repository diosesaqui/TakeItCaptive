import SwiftUI
import CaptiveCore

/// The saved version of onboarding screens 9 to 12 (spec, "Onboarding", Act 3),
/// reachable from Settings so the method can be reread at any time:
/// why it happens (Romans 12:2), how Jesus answered (Matthew 4:1-11), He spoke
/// to the storm (Mark 4:39), and your turn (2 Corinthians 10:5).
///
/// Static content, no services, so it has no view model.
struct HowJesusAnsweredView: View {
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
            sectionHeader(eyebrow: "Why it happens", title: "A mind that isn't renewed keeps agreeing")
            verseBlock(HowJesusAnsweredContent.romans12_2)
            bodyText(HowJesusAnsweredContent.whyItHappensLine)
        }
    }

    private var howJesusAnswered: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            sectionHeader(eyebrow: "Matthew 4:1-11", title: "How Jesus answered")
            bodyText(HowJesusAnsweredContent.wildernessIntro)
            VStack(spacing: Theme.Space.m) {
                ForEach(HowJesusAnsweredContent.temptations) { card in
                    temptationCard(card)
                }
            }
            bodyText(HowJesusAnsweredContent.wildernessOutro)
        }
    }

    private var spokeToTheStorm: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            sectionHeader(eyebrow: "Mark 4:39", title: "He spoke to the storm")
            verseBlock(HowJesusAnsweredContent.mark4_39)
            bodyText(HowJesusAnsweredContent.stormLine)
        }
    }

    private var yourTurn: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            sectionHeader(eyebrow: "Your turn", title: "Take every thought captive")
            verseBlock(HowJesusAnsweredContent.corinthians10_5)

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
    private func verseBlock(_ verse: HowJesusAnsweredContent.Verse) -> some View {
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

    private func referenceText(_ verse: HowJesusAnsweredContent.Verse) -> some View {
        Text("\(verse.reference) \u{00B7} \(verse.translation)")
            .themeText(.caption)
            .foregroundColor(Theme.Colors.goldText)
    }

    private func temptationCard(_ card: HowJesusAnsweredContent.Temptation) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            Text("\(card.number) of 3 \u{00B7} The thought")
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

            ThemeEyebrow("It is written")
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
        .accessibilityLabel("Temptation \(card.number) of 3. The thought: \(card.thought). Jesus answered, it is written: \(card.answer.text) \(card.answer.reference).")
    }

    private func methodStepRow(number: Int, step: HowJesusAnsweredContent.MethodStep) -> some View {
        HStack(alignment: .top, spacing: Theme.Space.s) {
            Text("\(number)")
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

/// Copy for this page. Lines in quotes come from the spec's onboarding
/// screens 9 to 12 so this page and onboarding say the same thing.
///
/// Verse wording: copied from SpeakLife's declarations library
/// (declarationsv10.json, NIV wording) where the verse appears there. Matthew
/// 4:7 and 4:10 are not in that file, so they use the NIV wording to match.
/// TODO(licensing): once the translation license is settled, replace every
/// verse here with the licensed translation's exact text (and follow the
/// user's translation setting if more than one is licensed).
enum HowJesusAnsweredContent {
    struct Verse: Equatable {
        let text: String
        let reference: String
        let translation: String
    }

    struct Temptation: Identifiable, Equatable {
        let number: Int
        /// The thought, retold in plain words (not a Scripture quote).
        let thought: String
        let answer: Verse
        var id: Int { number }
    }

    struct MethodStep: Identifiable, Equatable {
        let title: String
        let detail: String
        var id: String { title }
    }

    static let romans12_2 = Verse(
        text: "Do not conform to the pattern of this world, but be transformed by the renewing of your mind.",
        reference: "Romans 12:2",
        translation: "NIV"
    )
    static let whyItHappensLine = "You can be saved, forgiven, and still stuck, because a mind that isn't renewed keeps agreeing with the lie."

    static let wildernessIntro = "In the wilderness, Satan came with thoughts. Jesus didn't argue with them or ignore them. He answered each one: \u{201C}It is written.\u{201D}"

    static let temptations: [Temptation] = [
        Temptation(
            number: 1,
            thought: "You're hungry and alone out here. If You really are the Son of God, take care of Yourself. Turn these stones into bread.",
            answer: Verse(
                text: "Man shall not live on bread alone, but on every word that comes from the mouth of God.",
                reference: "Matthew 4:4",
                translation: "NIV"
            )
        ),
        Temptation(
            number: 2,
            thought: "Prove that God is really with You. Throw Yourself down and make Him catch You.",
            // Not in declarationsv10.json; NIV wording.
            answer: Verse(
                text: "It is also written: \u{2018}Do not put the Lord your God to the test.\u{2019}",
                reference: "Matthew 4:7",
                translation: "NIV"
            )
        ),
        Temptation(
            number: 3,
            thought: "All of this can be Yours, right now, the easy way. Just bow down to me.",
            // Not in declarationsv10.json; NIV wording.
            answer: Verse(
                text: "Away from me, Satan! For it is written: \u{2018}Worship the Lord your God, and serve him only.\u{2019}",
                reference: "Matthew 4:10",
                translation: "NIV"
            )
        ),
    ]

    static let wildernessOutro = "Three thoughts, three answers. Then the devil left Him."

    static let mark4_39 = Verse(
        text: "He got up, rebuked the wind and said to the waves, \u{2018}Quiet! Be still!\u{2019} Then the wind died down and it was completely calm.",
        reference: "Mark 4:39",
        translation: "NIV"
    )
    static let stormLine = "He didn't worry about the storm. He spoke to it."

    static let corinthians10_5 = Verse(
        text: "We demolish arguments and every pretension that sets itself up against the knowledge of God, and we take captive every thought to make it obedient to Christ.",
        reference: "2 Corinthians 10:5",
        translation: "NIV"
    )
    static let method = "Name it. Answer it. Beat it."
    static let methodSteps: [MethodStep] = [
        MethodStep(title: "Name it.", detail: "Call the thought what it is."),
        MethodStep(title: "Answer it.", detail: "Answer it with what God says."),
        MethodStep(title: "Beat it.", detail: "Speak the answer out loud."),
    ]
    static let closingLine = "Every thought you don't answer, you agree with."
}

#Preview {
    NavigationStack {
        HowJesusAnsweredView()
    }
}

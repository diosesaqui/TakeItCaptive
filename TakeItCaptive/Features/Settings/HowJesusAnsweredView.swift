import SwiftUI
import CaptiveCore

/// The saved version of onboarding screens 9 to 12 (spec, "Onboarding", Act 3),
/// reachable from Settings so the method can be reread at any time:
/// why it happens (Romans 12:2), how Jesus answered (Matthew 4:1-11), He spoke
/// to the storm (Mark 4:39), and your turn (2 Corinthians 10:5).
///
/// Static content, no services, so it has no view model.
struct HowJesusAnsweredView: View {
    private let eyebrowSize: CGFloat = 12
    private let titleSize: CGFloat = 26
    private let bodySize: CGFloat = 16
    private let verseSize: CGFloat = 20
    private let smallSize: CGFloat = 13
    private let methodSize: CGFloat = 22

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 44) {
                whyItHappens
                howJesusAnswered
                spokeToTheStorm
                yourTurn
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 28)
        }
        .background(Theme.Colors.night.ignoresSafeArea())
        .navigationTitle("How Jesus answered")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.Colors.night, for: .navigationBar)
        .preferredColorScheme(.dark)
    }

    // MARK: - Sections

    private var whyItHappens: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionHeader(eyebrow: "Why it happens", title: "A mind that isn't renewed keeps agreeing")
            verseBlock(HowJesusAnsweredContent.romans12_2)
            bodyText(HowJesusAnsweredContent.whyItHappensLine)
        }
    }

    private var howJesusAnswered: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionHeader(eyebrow: "Matthew 4:1-11", title: "How Jesus answered")
            bodyText(HowJesusAnsweredContent.wildernessIntro)
            ForEach(HowJesusAnsweredContent.temptations) { card in
                temptationCard(card)
            }
            bodyText(HowJesusAnsweredContent.wildernessOutro)
        }
    }

    private var spokeToTheStorm: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionHeader(eyebrow: "Mark 4:39", title: "He spoke to the storm")
            verseBlock(HowJesusAnsweredContent.mark4_39)
            bodyText(HowJesusAnsweredContent.stormLine)
        }
    }

    private var yourTurn: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionHeader(eyebrow: "Your turn", title: "Take every thought captive")
            verseBlock(HowJesusAnsweredContent.corinthians10_5)

            Text(HowJesusAnsweredContent.method)
                .font(Theme.Fonts.declaration(methodSize))
                .foregroundStyle(Theme.Colors.gold)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: 10) {
                ForEach(HowJesusAnsweredContent.methodSteps) { step in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(step.title)
                            .font(Theme.Fonts.ui(bodySize, weight: .semibold))
                            .foregroundStyle(Theme.Colors.textPrimary)
                        Text(step.detail)
                            .font(Theme.Fonts.ui(bodySize))
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }

            Text(HowJesusAnsweredContent.closingLine)
                .font(Theme.Fonts.verse(verseSize))
                .foregroundStyle(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
        }
    }

    // MARK: - Building blocks

    private func sectionHeader(eyebrow: String, title: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(eyebrow.uppercased())
                .font(Theme.Fonts.ui(eyebrowSize, weight: .semibold))
                .tracking(1.5)
                .foregroundStyle(Theme.Colors.gold)
            Text(title)
                .font(Theme.Fonts.verse(titleSize))
                .foregroundStyle(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func bodyText(_ text: String) -> some View {
        Text(text)
            .font(Theme.Fonts.ui(bodySize))
            .foregroundStyle(Theme.Colors.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func verseBlock(_ verse: HowJesusAnsweredContent.Verse) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Rectangle()
                .fill(Theme.Colors.gold)
                .frame(width: 2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                Text(verse.text)
                    .font(Theme.Fonts.verse(verseSize))
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(verse.reference) \u{00B7} \(verse.translation)")
                    .font(Theme.Fonts.ui(smallSize))
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    private func temptationCard(_ card: HowJesusAnsweredContent.Temptation) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("\(card.number) of 3 \u{00B7} The thought")
                .font(Theme.Fonts.ui(eyebrowSize, weight: .semibold))
                .foregroundStyle(Theme.Colors.chainGrey)
            Text(card.thought)
                .font(Theme.Fonts.ui(bodySize))
                .italic()
                .foregroundStyle(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Divider().overlay(Theme.Colors.goldDim)

            Text("It is written")
                .font(Theme.Fonts.ui(eyebrowSize, weight: .semibold))
                .tracking(1.5)
                .foregroundStyle(Theme.Colors.gold)
            Text(card.answer.text)
                .font(Theme.Fonts.verse(verseSize))
                .foregroundStyle(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text("\(card.answer.reference) \u{00B7} \(card.answer.translation)")
                .font(Theme.Fonts.ui(smallSize))
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Theme.Colors.nightRaised)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Temptation \(card.number) of 3. The thought: \(card.thought). Jesus answered, it is written: \(card.answer.text) \(card.answer.reference).")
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

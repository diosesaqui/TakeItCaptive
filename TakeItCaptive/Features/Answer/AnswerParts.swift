import SwiftUI
import CaptiveCore

/// The three parts of an answer, always in this order:
/// Name it (the rebuke, spoken to the thing), Answer it (the verse and its
/// reference in the user's language), Beat it (the declaration, in gold).
///
/// Shared by the Answer screen, onboarding's answer card and Captured, so the
/// order and look never drift between them. Display only.
struct AnswerParts: View {

    enum Size {
        /// The Answer screen: big verse, wide spacing.
        case large
        /// Inside a card (onboarding, History detail).
        case compact
    }

    let rebuke: String
    let verseText: String
    /// "Isaías 26:3 · RV1909".
    let reference: String
    let declaration: String
    var size: Size = .large
    /// Drives the staggered rise-in; pass true to show everything at once.
    var appeared: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: size == .large ? Theme.Space.xxl : Theme.Space.l) {
            if !rebuke.isEmpty {
                nameIt
                    .themeAppear(appeared, delay: 0.15)
            }
            answerIt
                .themeAppear(appeared, delay: 0.35)
            beatIt
                .themeAppear(appeared, delay: 0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Parts

    private var nameIt: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            ThemeEyebrow(String(localized: "Name it"))
                .accessibilityAddTraits(.isHeader)
            Text(rebuke)
                .themeText(.headline)
                .foregroundColor(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private var answerIt: some View {
        VStack(alignment: .leading, spacing: 0) {
            ThemeEyebrow(String(localized: "Answer it"))
                .accessibilityAddTraits(.isHeader)
            Text(verseText)
                .themeText(size == .large ? .verseLarge : .verse)
                .foregroundColor(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, size == .large ? Theme.Space.m : Theme.Space.s)
            Text(reference)
                .themeText(.eyebrow)
                .foregroundColor(Theme.Colors.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, size == .large ? Theme.Space.m : Theme.Space.xs)
        }
        .accessibilityElement(children: .combine)
    }

    private var beatIt: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            ThemeEyebrow(String(localized: "Beat it"))
                .accessibilityAddTraits(.isHeader)
            Text(declaration)
                .themeText(.declaration)
                .foregroundStyle(Theme.Gradients.goldText)
                .shadow(color: Theme.Colors.gold.opacity(0.22), radius: 14)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

extension AnswerParts {
    /// The three parts of a fresh answer.
    init(answer: Answer, size: Size = .large, appeared: Bool = true) {
        self.init(rebuke: answer.rebuke, verseText: answer.verseText,
                  reference: AnswerParts.referenceLine(answer.referenceDisplay, translation: answer.translation),
                  declaration: answer.declaration, size: size, appeared: appeared)
    }

    /// The three parts of a stored thought. A v1 thought has no rebuke, so
    /// Name it is left out rather than shown empty.
    init(record: ThoughtRecord, size: Size = .compact, appeared: Bool = true) {
        self.init(rebuke: record.rebuke, verseText: record.verseText,
                  reference: AnswerParts.referenceLine(record.verseReference, translation: record.translation),
                  declaration: record.declaration, size: size, appeared: appeared)
    }

    /// "Isaías 26:3 · RV1909", or the reference alone when there is no
    /// translation code.
    static func referenceLine(_ reference: String, translation: String) -> String {
        translation.isEmpty ? reference : "\(reference)  \u{00B7}  \(translation)"
    }
}

/// The same three parts, centered, for the screens where they are said out
/// loud (Speak it, onboarding's Beat it). The two spoken lines carry a short
/// cue so the order is plain: the rebuke first, to the thought, then the
/// declaration. The verse sits between them, quieter, as the ground the
/// declaration stands on. A v1 thought has no rebuke: then only the verse and
/// the declaration show, with no cues.
struct SpokenAnswerParts: View {

    let rebuke: String
    let verseText: String
    /// "Isaías 26:3 · RV1909".
    let reference: String
    let declaration: String
    /// Drives the staggered rise-in; pass true to show everything at once.
    var appeared: Bool = true

    private var hasRebuke: Bool {
        !rebuke.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(spacing: Theme.Space.l) {
            if hasRebuke {
                nameIt
                    .themeAppear(appeared, delay: 0.15)
            }
            if !verseText.isEmpty {
                answerIt
                    .themeAppear(appeared, delay: 0.3)
            }
            beatIt
                .themeAppear(appeared, delay: 0.45)
        }
        .frame(maxWidth: .infinity)
        .multilineTextAlignment(.center)
    }

    private var nameIt: some View {
        VStack(spacing: Theme.Space.xs) {
            ThemeEyebrow(String(localized: "Name it"))
                .accessibilityAddTraits(.isHeader)
            Text("Say this first, to the thought")
                .themeText(.caption)
                .foregroundColor(Theme.Colors.textSecondary)
            Text(rebuke)
                .themeText(.headline)
                .foregroundColor(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private var answerIt: some View {
        VStack(spacing: Theme.Space.xs) {
            ThemeEyebrow(String(localized: "Answer it"))
                .accessibilityAddTraits(.isHeader)
            Text(verseText)
                .themeText(.verse)
                .foregroundColor(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if !reference.isEmpty {
                Text(reference)
                    .themeText(.eyebrow)
                    .foregroundColor(Theme.Colors.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var beatIt: some View {
        VStack(spacing: Theme.Space.xs) {
            ThemeEyebrow(String(localized: "Beat it"))
                .accessibilityAddTraits(.isHeader)
            if hasRebuke {
                Text("Then say this")
                    .themeText(.caption)
                    .foregroundColor(Theme.Colors.textSecondary)
            }
            Text(declaration)
                .themeText(.declaration)
                .foregroundStyle(Theme.Gradients.goldText)
                .shadow(color: Theme.Colors.gold.opacity(0.22), radius: 14)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

extension SpokenAnswerParts {
    init(answer: Answer, appeared: Bool = true) {
        self.init(rebuke: answer.rebuke, verseText: answer.verseText,
                  reference: AnswerParts.referenceLine(answer.referenceDisplay, translation: answer.translation),
                  declaration: answer.declaration, appeared: appeared)
    }

    /// What is said out loud, in order, for the mic's pacing: the rebuke,
    /// then the declaration. The verse is read, not counted.
    static func spokenLines(rebuke: String, declaration: String) -> String {
        let trimmed = rebuke.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? declaration : trimmed + " " + declaration
    }
}

import SwiftUI
import CaptiveCore

/// "Whose voice is this?": the thought, three choices, and the three tests
/// one tap away. Choosing sends the thought for its answer, written for the
/// verdict, and the Answer screen takes this screen's place.
struct SortView: View {

    @EnvironmentObject private var router: AppRouter
    @StateObject private var model: SortViewModel
    @State private var appeared = false

    /// One of the three tests, one tap away under the choices. The verse is
    /// read from the bundled Bible in the app's language, never typed here.
    struct VoiceTest: Identifiable {
        let id: Int
        let question: String
        let verse: BundledVerse
    }

    /// Philippians 4:8, John 10:10, John 10:27.
    static var tests: [VoiceTest] {
        [
            VoiceTest(id: 1, question: String(localized: "Is it true by God's Word?"),
                      verse: BundledVerse(ScriptureRef.philippians4v8)),
            VoiceTest(id: 2, question: String(localized: "Does it steal, kill or destroy, or bring life?"),
                      verse: BundledVerse(ScriptureRef.john10v10)),
            VoiceTest(id: 3, question: String(localized: "Does it sound like the Shepherd?"),
                      verse: BundledVerse(ScriptureRef.john10v27)),
        ]
    }

    private let tests = SortView.tests

    @MainActor
    init(thought: String, inputMethod: InputMethod, inboxItemID: UUID? = nil, env: AppEnvironment) {
        _model = StateObject(wrappedValue: SortViewModel(thought: thought, inputMethod: inputMethod,
                                                         capture: env.capture, inboxItemID: inboxItemID,
                                                         quickCatch: env.quickCatch))
    }

    var body: some View {
        CuedScroll(spacing: Theme.Space.l, top: Theme.Space.l) {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                ThemeEyebrow(String(localized: "TEST IT"))
                Text("Whose voice is this?")
                    .themeText(.title)
                    .foregroundColor(Theme.Colors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text("Not every thought that shows up is yours.")
                    .themeText(.body)
                    .foregroundColor(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .themeAppear(appeared)

            Text("\u{201C}\(model.thought)\u{201D}")
                .themeText(.callout)
                .foregroundColor(Theme.Colors.thought)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(Text("Your thought: \(model.thought)"))
                .themeAppear(appeared, delay: 0.1)

            VStack(spacing: Theme.Space.s) {
                ForEach(VoiceVerdict.allCases, id: \.self) { verdict in
                    choiceRow(verdict)
                }
            }
            .themeAppear(appeared, delay: 0.2)

            if let message = model.declinedMessage {
                Text(message)
                    .themeText(.body)
                    .foregroundColor(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(Theme.Space.card)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .themeCard()
                    .transition(.opacity)
            }

            testsSection
                .themeAppear(appeared, delay: 0.3)
        }
        .premiumBackground(glow: 0.5)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .animation(.easeOut(duration: 0.25), value: model.testsOpened)
        .animation(.easeOut(duration: 0.25), value: model.declinedMessage)
        .onAppear { appeared = true }
    }

    // MARK: - Choices

    private func choiceRow(_ verdict: VoiceVerdict) -> some View {
        let isChosen = model.chosen == verdict
        return Button {
            choose(verdict)
        } label: {
            HStack(alignment: .center, spacing: Theme.Space.m) {
                Image(systemName: verdict.symbol)
                    .font(Theme.Fonts.ui(16, weight: .semibold))
                    .foregroundStyle(Theme.Colors.goldText)
                    .frame(width: Theme.Space.xxl, height: Theme.Space.xxl)
                    .premiumGlass(in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                    Text(verdict.title)
                        .themeText(.bodyEmphasis)
                        .foregroundColor(Theme.Colors.textPrimary)
                    Text(verdict.detail)
                        .themeText(.caption)
                        .foregroundColor(Theme.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                if isChosen && model.isSubmitting {
                    ProgressView()
                        .tint(Theme.Colors.gold)
                }
            }
            .padding(Theme.Space.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
            .premiumGlass(cornerRadius: Theme.Radius.medium,
                          tint: isChosen ? Theme.Colors.gold.opacity(0.25) : nil,
                          interactive: true)
        }
        .buttonStyle(GoldPressStyle(scale: 0.98, haptic: .selection))
        .disabled(model.isSubmitting)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Gets the answer written for this choice."))
    }

    // MARK: - Tests

    @ViewBuilder
    private var testsSection: some View {
        if model.testsOpened {
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                ThemeEyebrow(String(localized: "THREE TESTS"))
                ForEach(tests) { test in
                    VStack(alignment: .leading, spacing: Theme.Space.xs) {
                        Text(test.question)
                            .themeText(.bodyEmphasis)
                            .foregroundColor(Theme.Colors.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(test.verse.text)
                            .themeText(.verse)
                            .foregroundColor(Theme.Colors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(test.verse.citation)
                            .themeText(.eyebrow)
                            .foregroundColor(Theme.Colors.goldText)
                    }
                    .padding(Theme.Space.card)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .premiumGlass(cornerRadius: Theme.Radius.large)
                    .accessibilityElement(children: .combine)
                }
            }
            .transition(.opacity)
        } else {
            GlassButton(title: String(localized: "Not sure? Test it"), systemImage: "checklist") {
                model.openTests()
            }
            .accessibilityHint(Text("Shows three questions from Scripture to test the thought."))
        }
    }

    // MARK: - Routing

    private func choose(_ verdict: VoiceVerdict) {
        Task { @MainActor in
            guard let outcome = await model.choose(verdict) else { return }
            switch outcome {
            case .crisis:
                router.showCrisis()
            case .needsPaywall:
                router.showPaywall(.allowance)
            case .answered(let answer):
                Haptics.firm()
                router.replaceTop(with: .answer(AnswerBox(answer: answer)))
            case .declined:
                Haptics.soft()
            }
        }
    }
}

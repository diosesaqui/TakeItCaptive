import SwiftUI
import CaptiveCore

/// Speak it: hold the mic and say both spoken lines out loud, the rebuke
/// first (Name it), then the declaration (Beat it). Handles both
/// `.speakNew(AnswerBox)` and `.speakAgain(UUID)`.
struct SpeakItView: View {

    @EnvironmentObject private var router: AppRouter
    @StateObject private var model: SpeakItViewModel

    @MainActor
    init(mode: SpeakItViewModel.Mode, env: AppEnvironment) {
        _model = StateObject(wrappedValue: SpeakItViewModel(
            mode: mode,
            capture: env.capture,
            storage: env.storage,
            rescheduleReminders: { await env.rescheduleReminders() }
        ))
    }

    @State private var appeared = false
    @State private var compact = false

    var body: some View {
        ZStack {
            switch model.state {
            case .loading:
                ProgressView()
                    .tint(Theme.Colors.gold)
                    .accessibilityLabel("Loading")
            case .missing:
                missingState
            case .ready, .saving:
                content
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .readsCompactHeight($compact)
        .premiumBackground(glow: 0.6)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .task { await model.load() }
        .onAppear { appeared = true }
        .alert("Not saved", isPresented: errorBinding) {
            Button("OK", role: .cancel) { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    // MARK: - Content

    private var content: some View {
        CuedScroll(alignment: .center, spacing: compact ? Theme.Space.m : Theme.Space.l) {
            // The smallest iPhones give its room to the two lines; the mic's
            // own label says the same thing.
            if !compact {
                Text("Speak it out loud")
                    .themeText(.title)
                    .foregroundColor(Theme.Colors.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .themeAppear(appeared)
            }

            // Only what they say: the rebuke, then the declaration. They read
            // the verse just before this (Answer, History, or the reminder);
            // here it would push the declaration under the mic. A v1 thought
            // has no rebuke, so it keeps its verse.
            SpokenAnswerParts(rebuke: model.rebuke,
                              verseText: model.verseText,
                              reference: model.verseReference,
                              declaration: model.declaration,
                              showsVerse: model.rebuke.isEmpty,
                              appeared: appeared)

            if model.canMarkCameBack {
                cameBack
                    .themeAppear(appeared, delay: 0.6)
            }
        }
        .pinnedActions {
            VStack(spacing: Theme.Space.xs) {
                // Paced for both lines: the rebuke, then the declaration.
                HoldToSpeakMic(declaration: model.spokenLines, size: compact ? 72 : 100) { holdMs in
                    speak(holdMs)
                }
                .disabled(model.state == .saving)

                // The typed alternative to holding the mic. While saving, a
                // small spinner stands in its place.
                QuietButton(title: String(localized: "I spoke it"), style: .plain) {
                    speak(0)
                }
                .disabled(model.state == .saving)
                .accessibilityHint("Counts the rebuke and the declaration as spoken without holding the mic.")
                .opacity(model.state == .saving ? 0 : 1)
                .overlay {
                    if model.state == .saving {
                        ProgressView()
                            .tint(Theme.Colors.gold)
                            .accessibilityLabel("Saving")
                    }
                }
            }
            .themeAppear(appeared, delay: 0.45)
        }
    }

    /// "It came back": logs the return of a saved thought, then shows how
    /// often it has come back.
    private var cameBack: some View {
        VStack(spacing: Theme.Space.s) {
            if model.markedCameBack {
                Label("Marked. Now answer it again.", systemImage: "checkmark")
                    .themeText(.caption)
                    .foregroundColor(Theme.Colors.goldText)
            } else {
                QuietButton(title: String(localized: "It came back")) {
                    Haptics.selection()
                    Task { @MainActor in await model.markCameBack() }
                }
                .accessibilityHint("Logs that this thought showed up again, so you can watch it lose ground.")
            }
            if let recurrence = model.recurrence {
                RecurrenceSummaryView(summary: recurrence)
                    .padding(.horizontal, Theme.Space.l)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var missingState: some View {
        VStack(spacing: Theme.Space.l) {
            Text("This thought isn't here anymore.")
                .themeText(.headline)
                .foregroundColor(Theme.Colors.textPrimary)
                .multilineTextAlignment(.center)
            GoldButton(title: String(localized: "Back home")) {
                router.popToRoot()
            }
        }
        .padding(.horizontal, Theme.Space.screen)
    }

    // MARK: - Actions

    private func speak(_ holdMs: Int) {
        Task { @MainActor in
            guard let result = await model.speak(holdDurationMs: holdMs) else { return }
            router.push(.captured(SpokenBox(result: result)))
        }
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )
    }
}

import SwiftUI
import CaptiveCore

/// Speak it: hold the mic and say the declaration out loud. Handles both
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

    var body: some View {
        ZStack {
            Theme.Colors.night.ignoresSafeArea()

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
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .task { await model.load() }
        .alert("Not saved", isPresented: errorBinding) {
            Button("OK", role: .cancel) { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    // MARK: - Content

    private var content: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 16) {
                    Text("Speak it out loud")
                        .font(Theme.Fonts.ui(13, weight: .semibold))
                        .textCase(.uppercase)
                        .tracking(1.6)
                        .foregroundColor(Theme.Colors.textSecondary)
                        .accessibilityAddTraits(.isHeader)

                    Text(model.declaration)
                        .font(Theme.Fonts.declaration(26))
                        .foregroundColor(Theme.Colors.gold)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

                    if !model.verseReference.isEmpty {
                        Text(model.verseReference)
                            .font(Theme.Fonts.ui(13))
                            .foregroundColor(Theme.Colors.textSecondary)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.top, 24)
                .frame(maxWidth: .infinity)
            }

            VStack(spacing: 14) {
                HoldToSpeakMic(declaration: model.declaration) { holdMs in
                    speak(holdMs)
                }
                .disabled(model.state == .saving)

                // The typed alternative to holding the mic.
                Button {
                    speak(0)
                } label: {
                    Text("I spoke it")
                        .font(Theme.Fonts.ui(16, weight: .medium))
                        .underline()
                        .foregroundColor(Theme.Colors.textSecondary)
                        .padding(.vertical, 10)
                        .padding(.horizontal, 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(model.state == .saving)
                .accessibilityLabel("I spoke it")
                .accessibilityHint("Counts the declaration as spoken without holding the mic.")
            }
            .padding(.bottom, 24)
            .overlay {
                if model.state == .saving {
                    ProgressView()
                        .tint(Theme.Colors.gold)
                        .accessibilityLabel("Saving")
                }
            }
        }
    }

    private var missingState: some View {
        VStack(spacing: 20) {
            Text("This thought isn't here anymore.")
                .font(Theme.Fonts.ui(18, weight: .medium))
                .foregroundColor(Theme.Colors.textPrimary)
                .multilineTextAlignment(.center)
            GoldButton(title: "Back home") {
                router.popToRoot()
            }
            .padding(.horizontal, 28)
        }
        .padding(28)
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

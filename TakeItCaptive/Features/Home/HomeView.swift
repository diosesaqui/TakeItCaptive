import SwiftUI
import CaptiveCore

/// Home: mostly empty violet night. Counter at the top, History and Settings
/// behind small icons, one prompt, one field, one mic, "Answer it".
struct HomeView: View {

    @EnvironmentObject private var router: AppRouter
    @StateObject private var model: HomeViewModel
    @FocusState private var fieldFocused: Bool

    @MainActor
    init(env: AppEnvironment) {
        _model = StateObject(wrappedValue: HomeViewModel(
            capture: env.capture,
            storage: env.storage,
            speech: env.speech
        ))
    }

    var body: some View {
        ZStack {
            background

            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, 20)
                    .padding(.top, 8)

                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        Text("What thought is trying to take ground?")
                            .font(Theme.Fonts.verse(32))
                            .foregroundColor(Theme.Colors.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)

                        field

                        if let notice = model.notice {
                            Text(notice)
                                .font(Theme.Fonts.ui(14))
                                .foregroundColor(Theme.Colors.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 48)
                    .padding(.bottom, 24)
                }
                .scrollDismissesKeyboard(.interactively)

                GoldButton(title: "Answer it", isLoading: model.isSubmitting) {
                    submit()
                }
                .disabled(!model.canSubmit && !model.isSubmitting)
                .accessibilityHint("Finds a verse and a declaration that answer your thought.")
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            Task { @MainActor in await model.refreshCounter() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .thoughtsDidChange)) { _ in
            Task { @MainActor in await model.refreshCounter() }
        }
        .onDisappear { model.stopDictation() }
    }

    // MARK: - Pieces

    private var background: some View {
        ZStack {
            Theme.Colors.night
            LinearGradient(
                colors: [Theme.Colors.nightRaised.opacity(0.6), .clear],
                startPoint: .top,
                endPoint: .center
            )
        }
        .ignoresSafeArea()
    }

    private var topBar: some View {
        HStack(alignment: .center) {
            iconButton(systemName: "clock.arrow.circlepath", label: "History") {
                router.push(.history)
            }

            Spacer()

            VStack(spacing: 2) {
                RollingCounter(value: model.totalSpoken, font: Theme.Fonts.ui(26, weight: .semibold))
                    .foregroundColor(Theme.Colors.gold)
                Text("spoken")
                    .font(Theme.Fonts.ui(12))
                    .foregroundColor(Theme.Colors.textSecondary)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(model.totalSpoken) declarations spoken")

            Spacer()

            iconButton(systemName: "gearshape", label: "Settings") {
                router.push(.settings)
            }
        }
    }

    private func iconButton(systemName: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 20, weight: .regular))
                .foregroundColor(Theme.Colors.textSecondary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var field: some View {
        HStack(alignment: .bottom, spacing: 12) {
            TextField(
                "",
                text: $model.text,
                prompt: Text("Type it as it sounds in your head")
                    .foregroundColor(Theme.Colors.textSecondary.opacity(0.7)),
                axis: .vertical
            )
            .font(Theme.Fonts.ui(18))
            .foregroundColor(Theme.Colors.textPrimary)
            .tint(Theme.Colors.gold)
            .lineLimit(3...8)
            .focused($fieldFocused)
            .accessibilityLabel("Your thought")
            .accessibilityHint("Type the thought, or use the microphone button to dictate it.")

            Button {
                Task { @MainActor in await model.toggleDictation() }
            } label: {
                Image(systemName: model.isListening ? "stop.fill" : "mic.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(model.isListening ? Theme.Colors.night : Theme.Colors.gold)
                    .frame(width: 44, height: 44)
                    .background(
                        Circle().fill(model.isListening ? Theme.Colors.gold : Theme.Colors.nightRaised)
                    )
                    .overlay(
                        Circle().stroke(Theme.Colors.gold.opacity(0.5), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .disabled(model.isSubmitting)
            .accessibilityLabel(model.isListening ? "Stop dictation" : "Dictate your thought")
            .accessibilityHint(model.isListening
                ? "Stops listening and keeps what you said."
                : "Speak your thought and it is typed into the field. Nothing is recorded.")
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Theme.Colors.nightRaised)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(model.isListening ? Theme.Colors.gold.opacity(0.7) : Color.white.opacity(0.08), lineWidth: 1)
        )
    }

    // MARK: - Actions

    private func submit() {
        fieldFocused = false
        Task { @MainActor in
            guard let outcome = await model.submit() else { return }
            switch outcome {
            case .crisis:
                router.showCrisis()
            case .needsPaywall:
                router.showPaywall(.allowance)
            case .answered(let answer):
                router.push(.answer(AnswerBox(answer: answer)))
            }
        }
    }
}

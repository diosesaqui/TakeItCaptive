import SwiftUI
import CaptiveCore

/// The check-in, asked right on Home in place of its card: one question at a
/// time ("Is your body talking to you?"), Yes or No. A yes asks what it's
/// saying; at the end, what they caught is listed, each ready to answer.
struct GateCheckInCard: View {

    @ObservedObject var model: GateCheckInModel
    /// Called when the card closes, so Home rereads what it offers.
    let onClose: () -> Void

    @EnvironmentObject private var router: AppRouter
    @FocusState private var fieldFocused: Bool

    init(model: GateCheckInModel, onClose: @escaping () -> Void = {}) {
        _model = ObservedObject(wrappedValue: model)
        self.onClose = onClose
    }

    var body: some View {
        if let slot = model.slot {
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                header(slot)
                if let question = model.walk.current {
                    questionView(question)
                        .id(question)
                        .transition(.opacity)
                } else {
                    endView(slot)
                        .transition(.opacity)
                }
            }
            .padding(Theme.Space.m)
            .premiumGlass(cornerRadius: Theme.Radius.medium)
            .animation(.easeOut(duration: 0.25), value: model.walk)
            .animation(.easeOut(duration: 0.2), value: model.isWriting)
            .onChange(of: model.isWriting) { _, writing in
                fieldFocused = writing
            }
            .alert("Something went wrong", isPresented: errorBinding) {
                Button("OK", role: .cancel) { model.errorMessage = nil }
            } message: {
                Text(model.errorMessage ?? "")
            }
        }
    }

    // MARK: - Header

    private func header(_ slot: CheckInSlot) -> some View {
        HStack(alignment: .top, spacing: Theme.Space.s) {
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                ThemeEyebrow(eyebrow(slot))
                Text(slot == .morning ? String(localized: "Guard the gate") : String(localized: "Review the gate"))
                    .themeText(.bodyEmphasis)
                    .foregroundColor(Theme.Colors.textPrimary)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 0)
            Button {
                fieldFocused = false
                model.close()
                onClose()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.Colors.muted)
                    .frame(width: Theme.Space.tapTarget, height: Theme.Space.tapTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(GoldPressStyle(scale: 0.92, haptic: .selection))
            .accessibilityLabel(Text("Close the check-in"))
        }
    }

    private func eyebrow(_ slot: CheckInSlot) -> String {
        let name = slot == .morning ? String(localized: "MORNING CHECK-IN") : String(localized: "EVENING CHECK-IN")
        guard !model.walk.isFinished, model.walk.questions.count > 1 else { return name }
        let step = String(localized: "\(model.walk.position) of \(model.walk.questions.count)")
        return "\(name) · \(step)"
    }

    // MARK: - A question

    @ViewBuilder
    private func questionView(_ question: GateQuestion) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            Text(question.prompt)
                .themeText(.headline)
                .foregroundColor(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(question.hint)
                .themeText(.caption)
                .foregroundColor(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            if question == .cameBack {
                cameBackList
            } else if model.isWriting {
                writing(question)
            } else {
                yesNo
            }
        }
    }

    private var yesNo: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            HStack(spacing: Theme.Space.s) {
                GlassButton(title: String(localized: "Yes")) {
                    Haptics.selection()
                    model.sayYes()
                }
                GlassButton(title: String(localized: "No")) {
                    Haptics.selection()
                    model.sayNo()
                }
            }
            if model.walk.index > 0 {
                backButton
            }
        }
    }

    private func writing(_ question: GateQuestion) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            Text("What is it saying?")
                .themeText(.callout)
                .foregroundColor(Theme.Colors.textPrimary)
            TextField("", text: $model.draft,
                      prompt: Text(question.example).foregroundColor(Theme.Colors.muted),
                      axis: .vertical)
                .lineLimit(2...5)
                .focused($fieldFocused)
                .glassField(isFocused: fieldFocused)
                .accessibilityLabel(Text("What it's saying"))
            GlassButton(title: String(localized: "Catch it"), systemImage: "bolt.shield.fill") {
                fieldFocused = false
                if model.catchIt() {
                    Haptics.success()
                } else {
                    router.showCrisis()
                }
            }
            .disabled(!model.canCatch)
            backButton
        }
    }

    private var backButton: some View {
        Button {
            Haptics.selection()
            model.back()
        } label: {
            Label("Back", systemImage: "chevron.left")
                .themeText(.caption)
                .foregroundColor(Theme.Colors.textSecondary)
                .padding(.vertical, Theme.Space.xs)
        }
        .buttonStyle(GoldPressStyle(scale: 0.95, haptic: .off))
    }

    // MARK: - Evening: did any come back?

    private var cameBackList: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            ForEach(model.activeThoughts) { record in
                cameBackRow(record)
            }
            GlassButton(title: String(localized: "Next")) {
                Haptics.selection()
                model.answerCameBack()
            }
        }
    }

    private func cameBackRow(_ record: ThoughtRecord) -> some View {
        let marked = model.markedCameBack.contains(record.id)
        return VStack(alignment: .leading, spacing: Theme.Space.xs) {
            HStack(alignment: .top, spacing: Theme.Space.s) {
                Text("\u{201C}\(record.text)\u{201D}")
                    .themeText(.callout)
                    .foregroundColor(Theme.Colors.textPrimary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Button {
                    Haptics.selection()
                    Task { @MainActor in await model.markCameBack(record) }
                } label: {
                    Label(marked ? String(localized: "Marked") : String(localized: "It came back"),
                          systemImage: marked ? "checkmark" : "arrow.counterclockwise")
                        .themeText(.caption)
                        .foregroundColor(marked ? Theme.Colors.goldText : Theme.Colors.textSecondary)
                        .padding(.horizontal, Theme.Space.s)
                        .padding(.vertical, Theme.Space.xs)
                        .premiumGlass(in: Capsule(), interactive: true)
                }
                .buttonStyle(GoldPressStyle(scale: 0.95, haptic: .off))
                .disabled(marked)
            }
            RecurrenceSummaryView(summary: record.recurrence)
        }
        .padding(Theme.Space.s)
    }

    // MARK: - The end

    @ViewBuilder
    private func endView(_ slot: CheckInSlot) -> some View {
        let items = model.toAnswer
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            if items.isEmpty {
                Text(slot == .morning ? String(localized: "Nothing's pushing at the gate right now. Keep it shut today.")
                                      : String(localized: "Nothing waiting. The gate held today."))
                    .themeText(.body)
                    .foregroundColor(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(slot == .morning ? String(localized: "Here's what's talking. Answer it now:")
                                      : String(localized: "Still waiting to be answered:"))
                    .themeText(.headline)
                    .foregroundColor(Theme.Colors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(items) { item in
                    answerRow(item)
                }
                Text("Anything you don't answer now waits in your Inbox.")
                    .themeText(.caption)
                    .foregroundColor(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            GlassButton(title: String(localized: "Done")) {
                Haptics.success()
                model.close()
                onClose()
            }
        }
    }

    private func answerRow(_ item: CaughtThought) -> some View {
        Button {
            router.push(.sort(SortBox(thought: item.text, inputMethod: .typed, inboxItemID: item.id)))
        } label: {
            HStack(spacing: Theme.Space.s) {
                Text("\u{201C}\(item.text)\u{201D}")
                    .themeText(.callout)
                    .foregroundColor(Theme.Colors.textPrimary)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Text("Answer it")
                    .themeText(.caption)
                    .foregroundColor(Theme.Colors.goldText)
            }
            .padding(Theme.Space.m)
            .premiumGlass(cornerRadius: Theme.Radius.medium, interactive: true)
        }
        .buttonStyle(GoldPressStyle(scale: 0.98, haptic: .selection))
    }

    private var errorBinding: Binding<Bool> {
        Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })
    }
}

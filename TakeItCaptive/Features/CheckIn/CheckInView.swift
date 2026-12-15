import SwiftUI
import CaptiveCore

/// Morning: "Guard the gate". Catch what's trying to get in today, and see
/// today's declaration. Evening: "Review the gate". Answer what was caught
/// today and mark what came back. The verse comes from the bundled Bible.
struct CheckInView: View {

    @EnvironmentObject private var router: AppRouter
    @StateObject private var model: CheckInViewModel
    @FocusState private var fieldFocused: Bool
    @State private var appeared = false

    @MainActor
    init(slot: CheckInSlot, env: AppEnvironment) {
        _model = StateObject(wrappedValue: CheckInViewModel(
            slot: slot, capture: env.capture, storage: env.storage, quickCatch: env.quickCatch,
            progress: env.checkInProgress, safety: env.safety, analytics: env.analytics))
    }

    var body: some View {
        CuedScroll(spacing: Theme.Space.l, top: Theme.Space.l) {
            header
                .themeAppear(appeared)

            OnboardingVerseCard(model.verse)
                .themeAppear(appeared, delay: 0.15)

            Group {
                switch model.slot {
                case .morning: morning
                case .evening: evening
                }
            }
            .themeAppear(appeared, delay: 0.3)
        }
        .scrollDismissesKeyboard(.interactively)
        .pinnedActions {
            GoldButton(title: String(localized: "Done")) {
                fieldFocused = false
                model.finish()
                Haptics.success()
                router.popToRoot()
            }
        }
        .premiumBackground(glow: 0.5)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .onAppear {
            appeared = true
            model.start()
            Task { @MainActor in await model.load() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .quickCatchDidChange)) { _ in
            Task { @MainActor in await model.load() }
        }
        .alert("Something went wrong", isPresented: errorBinding) {
            Button("OK", role: .cancel) { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            ThemeEyebrow(model.slot == .morning ? String(localized: "MORNING CHECK-IN")
                                                : String(localized: "EVENING CHECK-IN"))
            Text(model.slot == .morning ? String(localized: "Guard the gate") : String(localized: "Review the gate"))
                .themeText(.title)
                .foregroundColor(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
    }

    // MARK: - Morning

    @ViewBuilder
    private var morning: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            Text("What's trying to get in today?")
                .themeText(.headline)
                .foregroundColor(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            TextField("", text: $model.catchText,
                      prompt: Text("Type it as it sounds in your head").foregroundColor(Theme.Colors.muted),
                      axis: .vertical)
                .lineLimit(2...5)
                .focused($fieldFocused)
                .glassField(isFocused: fieldFocused)
                .accessibilityLabel(Text("Your thought"))
            if model.canCatch {
                GlassButton(title: String(localized: "Catch it"), systemImage: "bolt.shield.fill") {
                    fieldFocused = false
                    if model.catchIt() {
                        Haptics.success()
                    } else {
                        router.showCrisis()
                    }
                }
            }
            if model.caughtHere > 0 {
                Label("Caught. Answer it tonight, or now from your Inbox.", systemImage: "checkmark")
                    .themeText(.caption)
                    .foregroundColor(Theme.Colors.goldText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }

        if let record = model.todaysDeclaration {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                ThemeEyebrow(String(localized: "TODAY'S DECLARATION"))
                Text(record.declaration)
                    .themeText(.declaration)
                    .foregroundStyle(Theme.Gradients.goldText)
                    .fixedSize(horizontal: false, vertical: true)
                GlassButton(title: String(localized: "Speak it"), systemImage: "mic.fill") {
                    router.push(.speakAgain(record.id))
                }
            }
        }
    }

    // MARK: - Evening

    @ViewBuilder
    private var evening: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            ThemeEyebrow(String(localized: "CAUGHT TODAY"))
            if model.caughtToday.isEmpty {
                Text("Nothing caught today and still waiting.")
                    .themeText(.body)
                    .foregroundColor(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(model.caughtToday) { item in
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
            }
        }

        if !model.activeThoughts.isEmpty {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                ThemeEyebrow(String(localized: "DID ANY COME BACK?"))
                ForEach(model.activeThoughts) { record in
                    cameBackRow(record)
                }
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
        .padding(Theme.Space.m)
        .premiumGlass(cornerRadius: Theme.Radius.medium)
    }

    private var errorBinding: Binding<Bool> {
        Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })
    }
}

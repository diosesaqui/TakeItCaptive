import SwiftUI
import CaptiveCore

/// History: Active and Overcome. Tap a thought to speak it again; swipe or
/// long-press to mark it overcome or move it back.
struct HistoryView: View {

    @EnvironmentObject private var router: AppRouter
    @StateObject private var model: HistoryViewModel

    @MainActor
    init(env: AppEnvironment) {
        _model = StateObject(wrappedValue: HistoryViewModel(
            storage: env.storage,
            capture: env.capture,
            rescheduleReminders: { await env.rescheduleReminders() }
        ))
    }

    var body: some View {
        ZStack {
            Theme.Colors.night.ignoresSafeArea()

            if model.hasLoaded && model.isEmpty {
                emptyState
            } else {
                list
            }
        }
        .navigationTitle("History")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.Colors.night, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .onAppear {
            Task { @MainActor in await model.load() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .thoughtsDidChange)) { _ in
            Task { @MainActor in await model.load() }
        }
        .alert("Something went wrong", isPresented: errorBinding) {
            Button("OK", role: .cancel) { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    // MARK: - List

    private var list: some View {
        List {
            if !model.active.isEmpty {
                Section {
                    ForEach(model.active) { record in
                        row(record)
                    }
                } header: {
                    sectionHeader("Active")
                }
            }

            if !model.overcome.isEmpty {
                Section {
                    ForEach(model.overcome) { record in
                        row(record)
                    }
                } header: {
                    sectionHeader("Overcome")
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(Theme.Fonts.ui(13, weight: .semibold))
            .textCase(.uppercase)
            .tracking(1.4)
            .foregroundColor(Theme.Colors.goldText)
            .accessibilityAddTraits(.isHeader)
    }

    private func row(_ record: ThoughtRecord) -> some View {
        Button {
            router.push(.speakAgain(record.id))
        } label: {
            HistoryRow(record: record)
        }
        .buttonStyle(.plain)
        .listRowBackground(Theme.Colors.nightRaised)
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            overcomeButton(record)
        }
        .contextMenu {
            overcomeButton(record)
        }
        .accessibilityHint("Double tap to speak it again.")
    }

    @ViewBuilder
    private func overcomeButton(_ record: ThoughtRecord) -> some View {
        if record.isOvercome {
            Button {
                Task { @MainActor in await model.setOvercome(record, false) }
            } label: {
                Label("Move back to active", systemImage: "arrow.uturn.backward")
            }
            .tint(Theme.Colors.chainGrey)
        } else {
            Button {
                Task { @MainActor in await model.setOvercome(record, true) }
            } label: {
                Label("Mark overcome", systemImage: "checkmark.seal")
            }
            .tint(Theme.Colors.goldDim)
        }
    }

    // MARK: - Empty

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "text.quote")
                .font(.system(size: 32, weight: .light))
                .foregroundColor(Theme.Colors.goldDim)
                .accessibilityHidden(true)
            Text("Nothing here yet")
                .font(Theme.Fonts.ui(18, weight: .semibold))
                .foregroundColor(Theme.Colors.textPrimary)
            Text("Every thought you answer is kept here, so you can speak it again.")
                .font(Theme.Fonts.ui(15))
                .foregroundColor(Theme.Colors.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .accessibilityElement(children: .combine)
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )
    }
}

/// One thought: the thought, its verse reference, the declaration and how
/// many times it has been spoken.
private struct HistoryRow: View {
    let record: ThoughtRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(record.text)
                .font(Theme.Fonts.ui(16, weight: .medium))
                .foregroundColor(record.isOvercome ? Theme.Colors.textSecondary : Theme.Colors.textPrimary)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)

            Text(record.verseReference)
                .font(Theme.Fonts.ui(13, weight: .medium))
                .foregroundColor(Theme.Colors.goldText)

            Text(record.declaration)
                .font(Theme.Fonts.declaration(15))
                .foregroundColor(Theme.Colors.gold)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)

            Text(record.timesSpoken == 1 ? "Spoken 1 time" : "Spoken \(record.timesSpoken) times")
                .font(Theme.Fonts.ui(12))
                .foregroundColor(Theme.Colors.textSecondary)
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

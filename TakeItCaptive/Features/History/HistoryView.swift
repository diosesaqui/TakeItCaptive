import SwiftUI
import CaptiveCore

/// History: Active and Overcome, each thought on a glass card. Tap a thought
/// to speak it again; swipe or long-press to mark it overcome or move it back.
/// Both sections always show, with their own empty state.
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
        list
            .premiumBackground(glow: 0.4)
            .navigationTitle("History")
            .navigationBarTitleDisplayMode(.inline)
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

    /// A List (not a ScrollView) so swipe actions keep working; every row is
    /// clear and carries its own glass.
    private var list: some View {
        List {
            if model.hasLoaded {
                sectionHeader(String(localized: "Active"), count: model.active.count, isFirst: true)
                if model.active.isEmpty {
                    emptyRow(systemImage: "text.bubble",
                             message: String(localized: "No thoughts yet. Name the first one on Home."))
                } else {
                    ForEach(model.active) { record in
                        row(record)
                    }
                }

                sectionHeader(String(localized: "Overcome"), count: model.overcome.count, isFirst: false)
                if model.overcome.isEmpty {
                    emptyRow(systemImage: "checkmark.seal",
                             message: String(localized: "When a thought is overcome, it moves here."))
                } else {
                    ForEach(model.overcome) { record in
                        row(record)
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, 0)
        .themeAppear(model.hasLoaded)
    }

    private func sectionHeader(_ title: String, count: Int, isFirst: Bool) -> some View {
        HStack(alignment: .firstTextBaseline) {
            ThemeEyebrow(title)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if count > 0 {
                Text(count.formatted())
                    .themeText(.caption)
                    .foregroundColor(Theme.Colors.muted)
                    .accessibilityLabel(Text("\(count) thoughts"))
            }
        }
        .listRowInsets(EdgeInsets(top: isFirst ? Theme.Space.m : Theme.Space.xl,
                                  leading: Theme.Space.screen,
                                  bottom: Theme.Space.xs,
                                  trailing: Theme.Space.screen))
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    private func row(_ record: ThoughtRecord) -> some View {
        Button {
            router.push(.speakAgain(record.id))
        } label: {
            HistoryCard(record: record)
        }
        .buttonStyle(GoldPressStyle(scale: 0.98, haptic: .selection))
        .listRowInsets(EdgeInsets(top: Theme.Space.xs,
                                  leading: Theme.Space.screen,
                                  bottom: Theme.Space.xs,
                                  trailing: Theme.Space.screen))
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            overcomeButton(record)
        }
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            if !record.isOvercome {
                cameBackButton(record)
            }
        }
        .contextMenu {
            if !record.isOvercome {
                cameBackButton(record)
            }
            overcomeButton(record)
        }
        .accessibilityHint("Double tap to speak it again. Swipe right if it came back.")
    }

    private func cameBackButton(_ record: ThoughtRecord) -> some View {
        Button {
            Haptics.selection()
            Task { @MainActor in await model.markCameBack(record) }
        } label: {
            Label("It came back", systemImage: "arrow.counterclockwise")
        }
        .tint(Theme.Colors.cloud)
    }

    @ViewBuilder
    private func overcomeButton(_ record: ThoughtRecord) -> some View {
        if record.isOvercome {
            Button {
                Haptics.selection()
                Task { @MainActor in await model.setOvercome(record, false) }
            } label: {
                Label("Move back to active", systemImage: "arrow.uturn.backward")
            }
            .tint(Theme.Colors.cloud)
        } else {
            Button {
                Haptics.selection()
                Task { @MainActor in await model.setOvercome(record, true) }
            } label: {
                Label("Mark overcome", systemImage: "checkmark.seal")
            }
            .tint(Theme.Colors.goldDim)
        }
    }

    // MARK: - Empty

    private func emptyRow(systemImage: String, message: String) -> some View {
        HStack(spacing: Theme.Space.s) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .regular))
                .foregroundColor(Theme.Colors.goldDim)
                .accessibilityHidden(true)
            Text(message)
                .themeText(.body)
                .foregroundColor(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(Theme.Space.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous)
                .strokeBorder(Theme.Colors.hairlineStrong,
                              style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
        }
        .listRowInsets(EdgeInsets(top: Theme.Space.xs,
                                  leading: Theme.Space.screen,
                                  bottom: Theme.Space.xs,
                                  trailing: Theme.Space.screen))
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .accessibilityElement(children: .combine)
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )
    }
}

/// One thought on glass: the thought in Playfair, then its answer in the
/// order it is spoken, small: Name it (the rebuke), Answer it (the verse and
/// its reference), Beat it (the declaration in gold), then a times-spoken
/// pill. A v1 thought has no rebuke, so that line is left out.
private struct HistoryCard: View {
    let record: ThoughtRecord

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            Text("\u{201C}\(record.text)\u{201D}")
                .themeText(.verse)
                .foregroundColor(record.isOvercome ? Theme.Colors.textSecondary : Theme.Colors.textPrimary)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)

            // Name it.
            if !record.rebuke.isEmpty {
                Text(record.rebuke)
                    .themeText(.bodyEmphasis)
                    .foregroundColor(Theme.Colors.textSecondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Answer it.
            if !record.verseText.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                    Text(record.verseText)
                        .font(Theme.Fonts.verse(15))
                        .lineSpacing(4)
                        .foregroundColor(Theme.Colors.textSecondary)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                    // Two lines: Spanish book names run longer
                    // ("1 Tesalonicenses 5:16–18 · RV1909").
                    Text(AnswerParts.referenceLine(record.verseReference, translation: record.translation))
                        .themeText(.eyebrow)
                        .foregroundColor(Theme.Colors.muted)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            // Beat it.
            Text(record.declaration)
                .themeText(.callout)
                .foregroundColor(record.isOvercome ? Theme.Colors.goldDim : Theme.Colors.goldText)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)

            HStack(alignment: .center, spacing: Theme.Space.xs) {
                if record.verseText.isEmpty {
                    Text(record.verseReference)
                        .themeText(.eyebrow)
                        .foregroundColor(Theme.Colors.muted)
                        .lineLimit(2)
                }

                Spacer(minLength: Theme.Space.xs)

                if record.isOvercome {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.Colors.goldDim)
                        .accessibilityLabel("Marked overcome")
                }

                Text("Spoken \(record.timesSpoken) times")
                    .themeText(.caption)
                    .foregroundColor(Theme.Colors.goldText)
                    .padding(.horizontal, Theme.Space.s)
                    .padding(.vertical, Theme.Space.xxs)
                    .background {
                        Capsule().fill(Theme.Colors.gold.opacity(0.12))
                    }
                    .overlay {
                        Capsule().strokeBorder(Theme.Colors.gold.opacity(0.32), lineWidth: 1)
                    }
            }
            .padding(.top, Theme.Space.xxs)

            RecurrenceSummaryView(summary: record.recurrence)
        }
        .padding(Theme.Space.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
        .premiumGlass(cornerRadius: Theme.Radius.large, interactive: true)
        .accessibilityElement(children: .combine)
    }
}

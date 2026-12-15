import SwiftUI
import CaptiveCore

/// "It came back": how often a saved thought has returned, in one line and
/// six small week bars (oldest on the left, the last 7 days on the right).
/// Shows nothing until it has come back once.
struct RecurrenceSummaryView: View {
    let summary: RecurrenceSummary
    var now: Date = Date()

    var body: some View {
        if summary.hasReturned {
            HStack(alignment: .center, spacing: Theme.Space.s) {
                VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                    Text(Self.line(summary, now: now))
                        .themeText(.caption)
                        .foregroundColor(Theme.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if summary.isFading(now: now) {
                        Text("Losing ground")
                            .themeText(.eyebrow)
                            .foregroundColor(Theme.Colors.goldText)
                    }
                }
                Spacer(minLength: Theme.Space.xs)
                RecurrenceBars(counts: summary.weeklyCounts(weeks: 6, now: now))
            }
            .accessibilityElement(children: .combine)
        }
    }

    /// "Came back 4 times, last 6 days ago".
    static func line(_ summary: RecurrenceSummary, now: Date = Date()) -> String {
        let times = String(localized: "Came back \(summary.times) times")
        guard let days = summary.daysSinceLast(now: now) else { return times }
        let last = days == 0
            ? String(localized: "last today")
            : String(localized: "last \(days) days ago")
        return times + ", " + last
    }
}

/// Six week bars, oldest first. The tallest week sets the scale.
struct RecurrenceBars: View {
    let counts: [Int]

    private let maxHeight: CGFloat = 22

    var body: some View {
        let top = max(counts.max() ?? 0, 1)
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(counts.indices, id: \.self) { index in
                let count = counts[index]
                Capsule()
                    .fill(count > 0 ? Theme.Colors.gold.opacity(index == counts.count - 1 ? 1 : 0.6)
                                    : Theme.Colors.hairlineStrong)
                    .frame(width: 5, height: count > 0 ? max(4, maxHeight * CGFloat(count) / CGFloat(top)) : 3)
            }
        }
        .frame(height: maxHeight, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

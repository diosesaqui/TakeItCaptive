import SwiftUI

/// The round clock: a gold ring that empties over the round, with the
/// seconds left inside. Drawn from the start date by a `TimelineView`, so
/// only this view redraws as time passes. Full before the round starts;
/// frozen once it ends.
struct StormTimerView: View {
    let startDate: Date?
    let endDate: Date?
    let length: TimeInterval

    @ScaledMetric(relativeTo: .headline) private var diameter: CGFloat = 54

    init(startDate: Date?, endDate: Date?, length: TimeInterval) {
        self.startDate = startDate
        self.endDate = endDate
        self.length = length
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.2)) { context in
            let left = remaining(at: context.date)
            let seconds = Int(left.rounded(.up))
            ZStack {
                Circle()
                    .stroke(Theme.Colors.hairlineStrong, lineWidth: 4)
                Circle()
                    .trim(from: 0, to: length > 0 ? CGFloat(left / length) : 0)
                    .stroke(Theme.Gradients.goldFill, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.2), value: left)
                Text(seconds, format: .number)
                    .font(Theme.Fonts.ui(17, weight: .semibold).monospacedDigit())
                    .foregroundColor(Theme.Colors.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(6)
            }
            .frame(width: diameter, height: diameter)
            .background(Circle().fill(Theme.Colors.nightDeep.opacity(0.45)))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Time left"))
            .accessibilityValue(Text("\(seconds) seconds"))
        }
    }

    private func remaining(at date: Date) -> TimeInterval {
        guard let startDate else { return length }
        let now = min(date, endDate ?? date)
        return min(max(length - now.timeIntervalSince(startDate), 0), length)
    }
}

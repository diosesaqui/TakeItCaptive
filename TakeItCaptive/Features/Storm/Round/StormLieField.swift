import SwiftUI
import CaptiveCore

/// The lies the storm speaks, floating in the clouds over the top half.
/// SwiftUI text (not SpriteKit labels), so Dynamic Type, localization and
/// VoiceOver all work. The current lie is emphasized; struck lies shatter
/// (under Reduce Motion they fade) and keep their place so nothing jumps.
///
/// Each lie reports its frame in window coordinates through `onFrame`, so
/// the bolt lands where the lie sits.
struct StormLieField: View {
    let cards: [StormCard]
    let currentIndex: Int?
    let struck: Set<Int>
    let revealed: Bool
    let reduceMotion: Bool
    let onFrame: (Int, CGRect) -> Void

    init(cards: [StormCard], currentIndex: Int?, struck: Set<Int>, revealed: Bool, reduceMotion: Bool,
         onFrame: @escaping (Int, CGRect) -> Void) {
        self.cards = cards
        self.currentIndex = currentIndex
        self.struck = struck
        self.revealed = revealed
        self.reduceMotion = reduceMotion
        self.onFrame = onFrame
    }

    var body: some View {
        VStack(spacing: Theme.Space.m) {
            ForEach(Array(cards.enumerated()), id: \.offset) { index, card in
                StormLieText(text: card.lie,
                             order: index,
                             isCurrent: index == currentIndex,
                             isStruck: struck.contains(index),
                             revealed: revealed,
                             reduceMotion: reduceMotion)
                    .frame(maxWidth: 300)
                    .background {
                        GeometryReader { geometry in
                            Color.clear
                                .onAppear { onFrame(index, geometry.frame(in: .global)) }
                                .onChange(of: geometry.frame(in: .global)) { _, frame in
                                    onFrame(index, frame)
                                }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: Self.alignment(for: index))
            }
        }
    }

    /// A loose zigzag, so the lies read as scattered through the clouds.
    private static func alignment(for index: Int) -> Alignment {
        switch index % 3 {
        case 0: return .leading
        case 1: return .trailing
        default: return .center
        }
    }
}

/// One lie: drifting gently, brighter when it is the one to answer.
private struct StormLieText: View {
    let text: String
    let order: Int
    let isCurrent: Bool
    let isStruck: Bool
    let revealed: Bool
    let reduceMotion: Bool

    @State private var bob = false

    var body: some View {
        StormShatterText(text: text,
                         shattered: isStruck,
                         reduceMotion: reduceMotion,
                         font: Theme.Fonts.verseEmphasis(isCurrent ? 23 : 18),
                         color: isCurrent ? Theme.Colors.textPrimary : Theme.Colors.thought)
            .shadow(color: isCurrent ? Theme.Colors.cloudLight.opacity(0.55) : Color.black.opacity(0.5),
                    radius: isCurrent ? 14 : 6)
            .opacity(revealed ? (isCurrent || isStruck ? 1 : 0.55) : 0)
            .scaleEffect(revealed || reduceMotion ? 1 : 0.94)
            .offset(y: bob ? -5 : 5)
            .animation(.easeOut(duration: 0.7).delay(Double(order) * 0.18), value: revealed)
            .animation(Theme.Motion.select, value: isCurrent)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 3.2 + Double(order) * 0.35).repeatForever(autoreverses: true)) {
                    bob = true
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(isCurrent ? Text("The storm says: \(text)") : Text(text))
            .accessibilityHidden(isStruck || !revealed)
    }
}

/// Text that breaks into word fragments when struck: each flies outward,
/// spins, warms toward gold, blurs and fades. Under Reduce Motion it fades.
struct StormShatterText: View {
    let text: String
    let shattered: Bool
    let reduceMotion: Bool
    let font: Font
    let color: Color

    var body: some View {
        if reduceMotion {
            Text(text)
                .font(font)
                .foregroundColor(color)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .opacity(shattered ? 0 : 1)
                .animation(.easeOut(duration: 0.45), value: shattered)
        } else {
            let words = text.split(whereSeparator: { $0.isWhitespace }).map(String.init)
            StormWrapLayout(spacing: 6, lineSpacing: 2) {
                ForEach(Array(words.enumerated()), id: \.offset) { index, word in
                    Text(word)
                        .font(font)
                        .foregroundColor(shattered ? Theme.Colors.goldLight : color)
                        .modifier(StormShard(index: index, count: words.count, active: shattered))
                }
            }
        }
    }
}

/// One fragment flying off: a fixed pseudo-random path per index, so the
/// break looks scattered but never jumps between renders.
private struct StormShard: ViewModifier {
    let index: Int
    let count: Int
    let active: Bool

    private func noise(_ seed: Double) -> Double {
        let value = sin(Double(index + 1) * seed) * 43_758.5453
        return value - floor(value)
    }

    func body(content: Content) -> some View {
        // Outward from the middle of the line, with some scatter.
        let middle = Double(max(count - 1, 1)) / 2
        let side = (Double(index) - middle) / max(middle, 1)
        let horizontal = CGFloat(side * 90 + (noise(12.9898) - 0.5) * 70)
        let vertical = CGFloat((noise(78.233) - 0.6) * 140)
        let spin = (noise(39.425) - 0.5) * 120
        let delay = Double(index) * 0.025
        return content
            .scaleEffect(active ? 0.7 : 1)
            .rotationEffect(.degrees(active ? spin : 0))
            .offset(x: active ? horizontal : 0, y: active ? vertical : 0)
            .blur(radius: active ? 6 : 0)
            .opacity(active ? 0 : 1)
            .animation(.easeOut(duration: 0.6).delay(delay), value: active)
    }
}

/// Lays pieces out in centered, wrapping lines.
struct StormWrapLayout: Layout {
    var spacing: CGFloat = 6
    var lineSpacing: CGFloat = 4

    init(spacing: CGFloat = 6, lineSpacing: CGFloat = 4) {
        self.spacing = spacing
        self.lineSpacing = lineSpacing
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        let rows = arrange(maxWidth: maxWidth, subviews: subviews)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.reduce(CGFloat(0)) { $0 + $1.height }
            + lineSpacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: min(width, maxWidth), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = arrange(maxWidth: bounds.width, subviews: subviews)
        var y = bounds.minY
        for row in rows {
            var x = bounds.minX + max((bounds.width - row.width) / 2, 0)
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private func arrange(maxWidth: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var current = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let needed = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            if needed > maxWidth && !current.indices.isEmpty {
                rows.append(current)
                current = Row(indices: [index], width: size.width, height: size.height)
            } else {
                current.indices.append(index)
                current.width = needed
                current.height = max(current.height, size.height)
            }
        }
        if !current.indices.isEmpty {
            rows.append(current)
        }
        return rows
    }
}

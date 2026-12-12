//
//  CaptiveLinkMark.swift
//  TakeItCaptive
//
//  The mark, drawn as vectors to match the app icon: a soft blue thought
//  cloud behind and to the left (puffs of overlapping circles, two small
//  thought dots trailing off lower left), and a gold speech bubble in front
//  and to the right with its tail at the bottom right. The thought, then
//  the word that answers it.
//
//    CaptiveMark(revealed:glow:haptic:)   the mark
//    CaptiveLinkMark(locked:glow:)        the old name, kept for its call
//                                         sites; it draws CaptiveMark
//
//  The reveal ("lock"): the cloud drifts in on appear; when `revealed`
//  flips to true the gold bubble rises and scales up in front of it on a
//  spring, a soft gold bloom swells behind it, and (with `haptic`) a heavy
//  haptic lands as it settles. Shown already revealed, it simply sits there
//  breathing. Reduce Motion skips the drift and the bob.
//
//  CaptiveLinkMark defaults `haptic` to false because the onboarding intro
//  fires its own `Haptics.heavy()` on the lock; when that screen moves to
//  CaptiveMark, drop its own call and let the mark do it.
//

import SwiftUI

struct CaptiveMark: View {
    /// false: only the thought cloud. true: the gold bubble has risen in front.
    var revealed: Bool = true
    /// The soft glows around the cloud and the gold bloom behind the bubble.
    var glow: Bool = true
    /// A heavy haptic as the bubble lands, when `revealed` flips to true.
    var haptic: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var cloudIn = false
    @State private var bloom: Double = 0
    @State private var floating = false

    init(revealed: Bool = true, glow: Bool = true, haptic: Bool = true) {
        self.revealed = revealed
        self.glow = glow
        self.haptic = haptic
    }

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                if glow {
                    glows(side: side)
                }
                cloud(side: side)
                bubble(side: side)
            }
            .frame(width: side, height: side)
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .onAppear { appear() }
        .onChange(of: revealed) { _, isRevealed in
            if isRevealed {
                reveal()
            } else {
                bloom = 0
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: Layers

    private func glows(side: CGFloat) -> some View {
        ZStack {
            // A cool aura behind the cloud.
            Circle()
                .fill(RadialGradient(colors: [Theme.Colors.cloud.opacity(cloudIn ? 0.32 : 0), .clear],
                                     center: .center, startRadius: 0, endRadius: side * 0.48))
                .frame(width: side * 0.96, height: side * 0.96)
                .offset(x: -side * 0.10, y: -side * 0.10)

            // The gold bloom behind the bubble: resting warmth, swelling on reveal.
            Circle()
                .fill(RadialGradient(colors: [Theme.Colors.bubbleGold.opacity(revealed ? 0.30 + 0.40 * bloom : 0),
                                              Theme.Colors.goldDeep.opacity(revealed ? 0.10 + 0.15 * bloom : 0),
                                              .clear],
                                     center: .center, startRadius: 0, endRadius: side * 0.5))
                .frame(width: side, height: side)
                .scaleEffect(0.85 + 0.25 * bloom)
                .offset(x: side * 0.14, y: side * 0.12)
                .animation(reduceMotion ? .easeOut(duration: 0.25) : Theme.Motion.land, value: revealed)
        }
        .allowsHitTesting(false)
    }

    private func cloud(side: CGFloat) -> some View {
        ThoughtCloudShape()
            .fill(LinearGradient(colors: [Theme.Colors.cloudLight, Theme.rgb(0x6F92D2), Theme.Colors.cloud],
                                 startPoint: .top, endPoint: .bottom))
            // A sheen on the upper puffs.
            .overlay(
                ThoughtCloudShape()
                    .fill(LinearGradient(colors: [Color.white.opacity(0.22), Color.white.opacity(0)],
                                         startPoint: .top, endPoint: .center))
            )
            .shadow(color: Theme.Colors.cloud.opacity(glow ? 0.45 : 0), radius: side * 0.05)
            .frame(width: side, height: side)
            .opacity(cloudIn ? 1 : 0)
            .scaleEffect(cloudIn ? 1 : 0.94)
            .offset(x: cloudIn ? 0 : -side * 0.10)
            // Idle drift, the opposite way to the bubble's bob.
            .offset(x: floating ? side * 0.008 : 0, y: floating ? side * 0.004 : 0)
    }

    /// Every measurement is a typed local: as one chain the type checker
    /// cannot solve it in reasonable time.
    private func bubble(side: CGFloat) -> some View {
        let width: CGFloat = side * 0.52
        let height: CGFloat = side * 0.48
        let edgeLight: CGFloat = max(side * 0.016, 1)
        let liftRadius: CGFloat = side * 0.035
        let liftDrop: CGFloat = side * 0.02
        let bloomRadius: CGFloat = side * 0.07
        let bloomOpacity: Double = glow && revealed ? 0.30 + 0.30 * bloom : 0
        let rise: CGFloat = revealed ? 0 : side * 0.10
        let seatX: CGFloat = side * 0.14
        let seatY: CGFloat = side * 0.16
        let bob: CGFloat = floating ? -side * 0.012 : 0
        let landing: Animation = reduceMotion ? .easeOut(duration: 0.25) : Theme.Motion.land

        return SpeechBubbleShape()
            .fill(Self.bubbleGold)
            // Inner edge light along the top.
            .overlay(
                SpeechBubbleShape()
                    .stroke(Self.edgeLight, lineWidth: edgeLight)
                    .clipShape(SpeechBubbleShape())
            )
            .frame(width: width, height: height)
            // Lift off the cloud, then the warm glow.
            .shadow(color: Theme.Colors.nightDeep.opacity(0.45), radius: liftRadius, x: 0, y: liftDrop)
            .shadow(color: Theme.Colors.bubbleGold.opacity(bloomOpacity), radius: bloomRadius)
            // The reveal: rise and grow from the tail's corner.
            .scaleEffect(revealed ? 1 : 0.55, anchor: .bottomTrailing)
            .opacity(revealed ? 1 : 0)
            .offset(y: rise)
            .animation(landing, value: revealed)
            // Seated in front of the cloud, lower right.
            .offset(x: seatX, y: seatY)
            // Idle bob.
            .offset(y: bob)
    }

    /// The bubble's gold, and the light along its top edge.
    private static let bubbleGold = LinearGradient(
        colors: [Theme.Colors.bubbleGold, Theme.Colors.gold,
                 Theme.Colors.goldDeep, Theme.Colors.bubbleOrange],
        startPoint: .topLeading, endPoint: .bottomTrailing)

    private static let edgeLight = LinearGradient(
        colors: [Color.white.opacity(0.6), Color.white.opacity(0)],
        startPoint: .top, endPoint: .center)

    // MARK: Motion

    private func appear() {
        if revealed || reduceMotion {
            cloudIn = true
        } else {
            withAnimation(.easeOut(duration: 1.2)) { cloudIn = true }
        }
        guard !reduceMotion else { return }
        withAnimation(.easeInOut(duration: 3.2).repeatForever(autoreverses: true)) { floating = true }
    }

    private func reveal() {
        cloudIn = true
        if reduceMotion {
            if haptic { Haptics.heavy() }
            return
        }
        Task { @MainActor in
            // The bubble is most of the way up: bloom and land together.
            try? await Task.sleep(nanoseconds: 220_000_000)
            withAnimation(.easeOut(duration: 0.35)) { bloom = 1 }
            if haptic { Haptics.heavy() }
            try? await Task.sleep(nanoseconds: 450_000_000)
            withAnimation(.easeInOut(duration: 1.4)) { bloom = 0 }
        }
    }
}

/// The old name for the mark, kept so its call sites keep working.
/// `locked` is CaptiveMark's `revealed`.
struct CaptiveLinkMark: View {
    var locked: Bool = true
    var glow: Bool = true
    var haptic: Bool = false

    init(locked: Bool = true, glow: Bool = true, haptic: Bool = false) {
        self.locked = locked
        self.glow = glow
        self.haptic = haptic
    }

    var body: some View {
        CaptiveMark(revealed: locked, glow: glow, haptic: haptic)
    }
}

// MARK: - Shapes

/// The icon's thought cloud: overlapping round puffs, filled as one shape,
/// plus two small thought dots trailing off lower left. Drawn in the
/// largest centered square of its rect, in the mark's layout (the cloud
/// sits upper left of center).
struct ThoughtCloudShape: Shape {
    var includesThoughtDots: Bool = true

    init(includesThoughtDots: Bool = true) {
        self.includesThoughtDots = includesThoughtDots
    }

    func path(in rect: CGRect) -> Path {
        let side = min(rect.width, rect.height)
        let originX = rect.midX - side / 2
        let originY = rect.midY - side / 2

        func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> CGRect {
            CGRect(x: originX + (x - r) * side,
                   y: originY + (y - r) * side,
                   width: 2 * r * side,
                   height: 2 * r * side)
        }

        // Centers and radii as fractions of the side. Every ellipse winds the
        // same way, so the default nonzero fill reads them as one cloud.
        var path = Path()
        path.addEllipse(in: circle(0.24, 0.41, 0.135))
        path.addEllipse(in: circle(0.37, 0.29, 0.165))
        path.addEllipse(in: circle(0.53, 0.31, 0.150))
        path.addEllipse(in: circle(0.40, 0.45, 0.150))
        path.addEllipse(in: circle(0.60, 0.43, 0.110))
        path.addEllipse(in: circle(0.27, 0.49, 0.100))
        if includesThoughtDots {
            path.addEllipse(in: circle(0.17, 0.665, 0.048))
            path.addEllipse(in: circle(0.09, 0.775, 0.030))
        }
        return path
    }
}

/// A rounded speech bubble with a short, softly curved tail at the bottom
/// right (the icon's), or at the bottom left. Drawn as one outline so a
/// stroke has no seam where the tail meets the body.
struct SpeechBubbleShape: Shape {
    var tailTrailing: Bool = true
    /// The tail's share of the shape's height.
    var tailFraction: CGFloat = 0.25

    init(tailTrailing: Bool = true, tailFraction: CGFloat = 0.25) {
        self.tailTrailing = tailTrailing
        self.tailFraction = tailFraction
    }

    func path(in rect: CGRect) -> Path {
        let tailHeight = rect.height * tailFraction
        let x0 = rect.minX
        let x1 = rect.maxX
        let y0 = rect.minY
        let y1 = rect.maxY - tailHeight
        let corner = min(rect.width, y1 - y0) * 0.30
        // The tail, drawn on the right; mirrored below for the left.
        let tailRight = x1 - corner
        let tailLeft = tailRight - rect.width * 0.20
        let tip = CGPoint(x: x1 - corner * 0.30, y: rect.maxY)

        var path = Path()
        path.move(to: CGPoint(x: x0 + corner, y: y0))
        path.addLine(to: CGPoint(x: x1 - corner, y: y0))
        path.addArc(tangent1End: CGPoint(x: x1, y: y0), tangent2End: CGPoint(x: x1, y: y0 + corner), radius: corner)
        path.addLine(to: CGPoint(x: x1, y: y1 - corner))
        path.addArc(tangent1End: CGPoint(x: x1, y: y1), tangent2End: CGPoint(x: tailRight, y: y1), radius: corner)
        path.addQuadCurve(to: tip,
                          control: CGPoint(x: tailRight + (tip.x - tailRight) * 0.55,
                                           y: y1 + tailHeight * 0.45))
        path.addQuadCurve(to: CGPoint(x: tailLeft, y: y1),
                          control: CGPoint(x: tailLeft + (tip.x - tailLeft) * 0.40,
                                           y: y1 + tailHeight * 0.75))
        path.addLine(to: CGPoint(x: x0 + corner, y: y1))
        path.addArc(tangent1End: CGPoint(x: x0, y: y1), tangent2End: CGPoint(x: x0, y: y1 - corner), radius: corner)
        path.addLine(to: CGPoint(x: x0, y: y0 + corner))
        path.addArc(tangent1End: CGPoint(x: x0, y: y0), tangent2End: CGPoint(x: x0 + corner, y: y0), radius: corner)
        path.closeSubpath()

        guard !tailTrailing else { return path }
        // Mirror across the vertical center line.
        let mirror = CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 2 * rect.midX, ty: 0)
        return path.applying(mirror)
    }
}

/// The app's name in Playfair Display semibold with its last word in gold:
/// "Take It Captive" in English, "Cautivo" in Spanish (the String Catalog
/// holds the name, so the mark follows the app's language).
struct CaptiveWordmark: View {
    var size: CGFloat = 22

    private var name: String { String(localized: "Take It Captive", comment: "The app's name") }

    var body: some View {
        let words = name.split(separator: " ").map(String.init)
        let lead = words.dropLast().joined(separator: " ")
        let last = words.last ?? name
        return (Text(verbatim: lead.isEmpty ? "" : lead + " ").foregroundColor(Theme.Colors.textPrimary)
            + Text(verbatim: last).foregroundColor(Theme.Colors.gold))
            .font(Theme.Fonts.verseEmphasis(size))
            .tracking(-0.3)
            .accessibilityLabel(name)
    }
}

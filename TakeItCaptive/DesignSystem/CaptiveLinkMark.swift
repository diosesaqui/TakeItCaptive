//
//  CaptiveLinkMark.swift
//  TakeItCaptive
//
//  The Captive Link mark built from SwiftUI shapes: a gold speech bubble
//  interlocked with a dim violet-grey chain link. Onboarding's opening beat
//  swings the bubble through the link and locks it, the way the inheritance
//  arm's gem catches fire.
//
//  TODO(design): replace with the designer's Lottie or Rive lock animation
//  and the final mark (see the Logo brief in the spec). The geometry here is
//  the direction sketch: two rounded shapes of equal stroke weight at about
//  45 degrees, bubble over the link at the top crossing and under it at the
//  bottom crossing.
//

import SwiftUI

struct CaptiveLinkMark: View {
    /// false: the bubble hangs apart from the link. true: swung through and locked.
    var locked: Bool = true
    var glow: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var floating = false

    init(locked: Bool = true, glow: Bool = true) {
        self.locked = locked
        self.glow = glow
    }

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let stroke = max(side * 0.075, 2)
            ZStack {
                if glow {
                    Circle()
                        .fill(RadialGradient(colors: [Theme.Colors.gold.opacity(locked ? 0.30 : 0.06), .clear],
                                             center: .center, startRadius: 0, endRadius: side * 0.75))
                        .frame(width: side * 1.6, height: side * 1.6)
                }

                link(side: side, stroke: stroke)

                bubble(side: side, stroke: stroke)

                // The bottom crossing: the link passes back over the bubble,
                // so the two read as truly interlocked once locked.
                link(side: side, stroke: stroke)
                    .mask(
                        VStack(spacing: 0) {
                            Color.clear
                            Color.black
                        }
                        .frame(width: side, height: side)
                    )
                    .opacity(locked ? 1 : 0)
            }
            .frame(width: side, height: side)
            .offset(y: floating && locked ? -3 : 0)
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.7, dampingFraction: 0.55), value: locked)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) { floating = true }
        }
        .accessibilityHidden(true)
    }

    private func link(side: CGFloat, stroke: CGFloat) -> some View {
        Capsule()
            .stroke(Theme.Colors.chainGrey.opacity(0.45), lineWidth: stroke)
            .frame(width: side * 0.62, height: side * 0.30)
            .rotationEffect(.degrees(-45))
            .offset(x: -side * 0.13, y: side * 0.13)
    }

    private func bubble(side: CGFloat, stroke: CGFloat) -> some View {
        SpeechBubbleShape()
            .stroke(
                LinearGradient(colors: [Theme.Colors.goldLight, Theme.Colors.gold, Theme.Colors.goldDeep],
                               startPoint: .top, endPoint: .bottom),
                style: StrokeStyle(lineWidth: stroke, lineCap: .round, lineJoin: .round)
            )
            .frame(width: side * 0.54, height: side * 0.46)
            .shadow(color: Theme.Colors.gold.opacity(locked && glow ? 0.55 : 0), radius: side * 0.06)
            // Apart: up and to the right, tipped back. Locked: seated over the link.
            .rotationEffect(.degrees(locked ? 0 : 38))
            .offset(x: locked ? side * 0.12 : side * 0.30,
                    y: locked ? -side * 0.10 : -side * 0.30)
            .opacity(locked ? 1 : 0.85)
    }
}

/// A rounded speech bubble with a short tail at the bottom left, drawn as
/// one outline so the stroke has no seam where the tail meets the body.
struct SpeechBubbleShape: Shape {
    func path(in rect: CGRect) -> Path {
        let tailHeight = rect.height * 0.20
        let x0 = rect.minX
        let x1 = rect.maxX
        let y0 = rect.minY
        let y1 = rect.maxY - tailHeight
        let corner = min(rect.width, y1 - y0) * 0.32
        let tailLeft = x0 + corner
        let tailRight = tailLeft + rect.width * 0.20
        let tailTip = CGPoint(x: x0 + corner * 0.35, y: rect.maxY)

        var path = Path()
        path.move(to: CGPoint(x: x0 + corner, y: y0))
        path.addLine(to: CGPoint(x: x1 - corner, y: y0))
        path.addArc(tangent1End: CGPoint(x: x1, y: y0), tangent2End: CGPoint(x: x1, y: y0 + corner), radius: corner)
        path.addLine(to: CGPoint(x: x1, y: y1 - corner))
        path.addArc(tangent1End: CGPoint(x: x1, y: y1), tangent2End: CGPoint(x: x1 - corner, y: y1), radius: corner)
        path.addLine(to: CGPoint(x: tailRight, y: y1))
        path.addLine(to: tailTip)
        path.addLine(to: CGPoint(x: tailLeft, y: y1))
        path.addArc(tangent1End: CGPoint(x: x0, y: y1), tangent2End: CGPoint(x: x0, y: y1 - corner), radius: corner)
        path.addLine(to: CGPoint(x: x0, y: y0 + corner))
        path.addArc(tangent1End: CGPoint(x: x0, y: y0), tangent2End: CGPoint(x: x0 + corner, y: y0), radius: corner)
        path.closeSubpath()
        return path
    }
}

/// "Take It Captive" in Playfair Display semibold with "Captive" in gold.
struct CaptiveWordmark: View {
    var size: CGFloat = 22

    var body: some View {
        (Text("Take It ").foregroundColor(Theme.Colors.textPrimary)
            + Text("Captive").foregroundColor(Theme.Colors.gold))
            .font(Theme.Fonts.verseEmphasis(size))
            .accessibilityLabel("Take It Captive")
    }
}

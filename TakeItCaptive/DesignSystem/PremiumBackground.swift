//
//  PremiumBackground.swift
//  TakeItCaptive
//
//  The canvas behind every screen: the icon's navy deepening toward the
//  bottom, three very soft pools of light (cloud blue, its pale highlight,
//  and a faint gold) drifting so slowly you feel it more than see it, and a
//  fine film grain over everything so the gradient never bands.
//
//      SomeScreen().premiumBackground()
//
//  Cheap by design: the pools are radial gradients (no blur pass), they
//  drift by offset on a long repeating animation that Core Animation runs
//  on its own, and the grain is drawn once into a Canvas. Reduce Motion
//  holds the light still.
//

import SwiftUI

struct PremiumBackground: View {
    /// 0 to 1: how strongly the gold pool shows. 1 on onboarding and the
    /// paywall, lower on working screens.
    var glow: Double = 1
    /// Film grain on or off.
    var grain: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var driftA = false
    @State private var driftB = false

    init(glow: Double = 1, grain: Bool = true) {
        self.glow = glow
        self.grain = grain
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                Theme.Gradients.night

                // Cloud blue, upper left: the thought.
                LightPool(color: Theme.Colors.cloud, opacity: 0.42, radius: w * 0.95)
                    .position(x: w * 0.12, y: h * 0.16)
                    .offset(x: driftA ? w * 0.10 : -w * 0.04,
                            y: driftA ? h * 0.05 : -h * 0.02)

                // Pale cloud highlight, lower right.
                LightPool(color: Theme.Colors.cloudLight, opacity: 0.14, radius: w * 0.85)
                    .position(x: w * 0.92, y: h * 0.78)
                    .offset(x: driftB ? -w * 0.10 : w * 0.03,
                            y: driftB ? -h * 0.06 : h * 0.02)

                // Faint gold, upper right: the answer.
                LightPool(color: Theme.Colors.bubbleGold, opacity: 0.13 * glow, radius: w * 0.7)
                    .position(x: w * 0.84, y: h * 0.08)
                    .offset(x: driftB ? -w * 0.06 : w * 0.02,
                            y: driftA ? h * 0.04 : 0)

                // A gentle vignette so the edges sit back.
                RadialGradient(colors: [.clear, Theme.Colors.nightDeep.opacity(0.55)],
                               center: .center,
                               startRadius: min(w, h) * 0.35,
                               endRadius: max(w, h) * 0.75)
            }
            .frame(width: w, height: h)
        }
        // Outside the GeometryReader, so the drift never asks it to redraw.
        .overlay {
            if grain {
                FilmGrain()
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { startDrift() }
    }

    private func startDrift() {
        guard !reduceMotion else { return }
        withAnimation(.easeInOut(duration: 17).repeatForever(autoreverses: true)) { driftA = true }
        withAnimation(.easeInOut(duration: 23).repeatForever(autoreverses: true)) { driftB = true }
    }
}

/// One soft pool of light: a radial gradient that fades to nothing, so it
/// needs no blur.
private struct LightPool: View {
    let color: Color
    let opacity: Double
    let radius: CGFloat

    var body: some View {
        Circle()
            .fill(RadialGradient(colors: [color.opacity(opacity),
                                          color.opacity(opacity * 0.45),
                                          color.opacity(opacity * 0.12),
                                          color.opacity(0)],
                                 center: .center,
                                 startRadius: 0,
                                 endRadius: radius))
            .frame(width: radius * 2, height: radius * 2)
    }
}

/// Fine film grain: a few thousand deterministic specks, light and dark,
/// drawn once and blended over the canvas.
struct FilmGrain: View {
    /// Overall strength, 0 to 1.
    var intensity: Double = 1

    init(intensity: Double = 1) {
        self.intensity = intensity
    }

    var body: some View {
        Canvas(opaque: false, rendersAsynchronously: true) { context, size in
            var light = Path()
            var dark = Path()
            // A fixed seed, so the grain is the same on every launch and
            // never shimmers between redraws.
            var seed: UInt64 = 0x9E37_79B9_7F4A_7C15
            func next() -> Double {
                // SplitMix64.
                seed &+= 0x9E37_79B9_7F4A_7C15
                var z = seed
                z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
                z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
                z = z ^ (z >> 31)
                return Double(z >> 11) / Double(UInt64(1) << 53)
            }
            let count = Int(size.width * size.height / 70)
            for index in 0..<count {
                let x = CGFloat(next()) * size.width
                let y = CGFloat(next()) * size.height
                let side: CGFloat = next() < 0.85 ? 1 : 1.5
                let rect = CGRect(x: x, y: y, width: side, height: side)
                if index % 2 == 0 {
                    light.addRect(rect)
                } else {
                    dark.addRect(rect)
                }
            }
            context.fill(light, with: .color(Color.white.opacity(0.07 * intensity)))
            context.fill(dark, with: .color(Color.black.opacity(0.10 * intensity)))
        }
        .blendMode(.overlay)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Puts the premium canvas behind this view, edge to edge.
    func premiumBackground(glow: Double = 1, grain: Bool = true) -> some View {
        background {
            PremiumBackground(glow: glow, grain: grain)
        }
    }
}

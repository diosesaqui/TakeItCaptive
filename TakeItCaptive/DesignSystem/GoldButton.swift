//
//  GoldButton.swift
//  TakeItCaptive
//
//  The gold call to action from the inheritance onboarding (InheritanceCTA):
//  a gold capsule that sinks under the thumb, springs back on release, and
//  has a slow band of light sweeping across it every few seconds.
//

import SwiftUI

struct GoldButton: View {
    let title: String
    var isLoading: Bool = false
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    init(title: String, isLoading: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.isLoading = isLoading
        self.action = action
    }

    var body: some View {
        Button {
            guard !isLoading else { return }
            Haptics.firm()
            action()
        } label: {
            ZStack {
                if isLoading {
                    ProgressView()
                        .tint(Theme.Colors.ink)
                } else {
                    Text(title)
                        .font(Theme.Fonts.ui(17, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
            }
            .foregroundColor(Theme.Colors.ink)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 56)
            .padding(.horizontal, 16)
            .background(
                Capsule()
                    .fill(Theme.Gradients.goldFill)
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.55), lineWidth: 1).blendMode(.overlay))
                    .goldShimmer()
            )
            .shadow(color: Theme.Colors.gold.opacity(isEnabled ? 0.35 : 0), radius: 18, y: 8)
            .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
            .opacity(isEnabled ? 1 : 0.55)
        }
        .buttonStyle(GoldPressStyle())
        .accessibilityLabel(isLoading ? "\(title), loading" : title)
    }
}

/// A quiet text button for the secondary choice under a GoldButton.
struct QuietButton: View {
    let title: String
    let action: () -> Void

    init(title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button {
            Haptics.soft()
            action()
        } label: {
            Text(title)
                .font(Theme.Fonts.ui(15, weight: .medium))
                .foregroundColor(Theme.Colors.textSecondary)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(GoldPressStyle(scale: 0.98))
    }
}

// MARK: - Press

/// Sinks and dims slightly under the thumb, springs back on release.
struct GoldPressStyle: ButtonStyle {
    var scale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .brightness(configuration.isPressed ? -0.04 : 0)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

// MARK: - Shimmer

/// A slow band of light that sweeps across a gold surface every few seconds.
/// Off under Reduce Motion.
struct GoldShimmer: ViewModifier {
    @State private var phase: CGFloat = -1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init() {}

    func body(content: Content) -> some View {
        content.overlay(
            GeometryReader { geo in
                LinearGradient(colors: [.clear, .white.opacity(0.45), .clear],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: geo.size.width * 0.4)
                    .rotationEffect(.degrees(20))
                    .offset(x: phase * geo.size.width * 1.4)
                    .blendMode(.plusLighter)
            }
            .mask(content)
            .allowsHitTesting(false)
            .opacity(reduceMotion ? 0 : 1)
            .accessibilityHidden(true)
        )
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.6).delay(1.2).repeatForever(autoreverses: false)) { phase = 1.2 }
        }
    }
}

extension View {
    func goldShimmer() -> some View { modifier(GoldShimmer()) }
}

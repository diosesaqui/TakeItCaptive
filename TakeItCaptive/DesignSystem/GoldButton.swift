//
//  GoldButton.swift
//  TakeItCaptive
//
//  Buttons.
//
//    GoldButton    the one primary action on a screen: a gold pill (the icon
//                  bubble's #FEC249 to #F29533), navy Poppins SemiBold label,
//                  an inner highlight, a soft gold glow, a slow faint band of
//                  light, and a medium haptic the moment the thumb lands.
//    GlassButton   a secondary action: a glass pill, white label, optional
//                  SF Symbol.
//    QuietButton   the secondary choice under a GoldButton ("Not now").
//                  Glass by default; `style: .plain` for a bare text decline.
//
//  All of them sink to 97 to 98 percent under the thumb and spring back.
//
//    .pinnedActions { }   pins a screen's buttons to the bottom with
//                  `.safeAreaInset(edge: .bottom)`, on a fade, so scrolling
//                  content always ends above them and never sits under them.
//

import SwiftUI

// MARK: - Gold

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
            action()
        } label: {
            ZStack {
                if isLoading {
                    ProgressView()
                        .tint(Theme.Colors.ink)
                } else {
                    Text(title)
                        .themeText(.button)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
            }
            .foregroundColor(Theme.Colors.ink)
            .frame(maxWidth: .infinity)
            .frame(minHeight: Theme.Space.control)
            .padding(.horizontal, Theme.Space.m)
            .background(GoldSurface(shimmer: isEnabled && !isLoading))
            // The glow: warm and wide, then a tight contact shadow.
            .shadow(color: Theme.Colors.goldDeep.opacity(isEnabled ? 0.38 : 0), radius: 22, x: 0, y: 10)
            .shadow(color: Color.black.opacity(0.35), radius: 3, x: 0, y: 2)
            .saturation(isEnabled ? 1 : 0.35)
            .opacity(isEnabled ? 1 : 0.6)
        }
        .buttonStyle(GoldPressStyle(scale: 0.97, haptic: isLoading ? .off : .confirm))
        .accessibilityLabel(isLoading ? String(localized: "\(title), loading") : title)
    }
}

/// The gold pill itself: gradient, inner highlight, edge light, shimmer.
private struct GoldSurface: View {
    let shimmer: Bool

    var body: some View {
        ZStack {
            Capsule().fill(Theme.Gradients.goldFill)
            // Inner highlight: a soft sheen over the top half.
            Capsule()
                .fill(LinearGradient(colors: [Color.white.opacity(0.32), Color.white.opacity(0)],
                                     startPoint: .top, endPoint: .center))
                .padding(1.5)
            // Edge light on top, a warmer shade along the bottom.
            Capsule()
                .strokeBorder(LinearGradient(colors: [Color.white.opacity(0.7),
                                                      Color.white.opacity(0.08),
                                                      Theme.Colors.bubbleOrange.opacity(0.55)],
                                             startPoint: .top, endPoint: .bottom),
                              lineWidth: 1)
        }
        .modifier(GoldShimmer(active: shimmer))
        .accessibilityHidden(true)
    }
}

// MARK: - Pinned actions

extension View {
    /// Pins a screen's actions (a GoldButton, and maybe a QuietButton under
    /// it) to the bottom edge with `.safeAreaInset(edge: .bottom)`. Apply it
    /// to the screen's ScrollView (or a GeometryReader around it): the scroll
    /// content is inset by the bar's height, so its last line always scrolls
    /// clear of the buttons, at any Dynamic Type size and text length, and
    /// whatever passes beneath fades out instead of meeting a hard edge.
    ///
    /// The bar gets the screen's side margin and bottom margin; don't add
    /// them again.
    func pinnedActions<Actions: View>(@ViewBuilder _ actions: () -> Actions) -> some View {
        modifier(PinnedActions(actions: actions()))
    }
}

private struct PinnedActions<Actions: View>: ViewModifier {
    let actions: Actions

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            actions
                .frame(maxWidth: .infinity)
                .padding(.horizontal, Theme.Space.screen)
                .padding(.top, Theme.Space.m)
                .padding(.bottom, Theme.Space.screenBottom)
                .background {
                    // Content fades out under the buttons.
                    LinearGradient(stops: [Gradient.Stop(color: Theme.Colors.nightDeep.opacity(0), location: 0),
                                           Gradient.Stop(color: Theme.Colors.nightDeep.opacity(0.92), location: 0.5)],
                                   startPoint: .top, endPoint: .bottom)
                        .ignoresSafeArea(edges: .bottom)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
        }
    }
}

// MARK: - Glass

/// A secondary action on a glass pill.
struct GlassButton: View {
    let title: String
    var systemImage: String? = nil
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    init(title: String, systemImage: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Space.xs) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(Theme.Fonts.ui(15, weight: .semibold))
                        .foregroundColor(Theme.Colors.goldText)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .themeText(.callout)
                    .foregroundColor(Theme.Colors.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 52)
            .padding(.horizontal, Theme.Space.card)
            .contentShape(Capsule())
            .premiumGlass(in: Capsule(), interactive: true)
            .opacity(isEnabled ? 1 : 0.5)
        }
        .buttonStyle(GoldPressStyle(scale: 0.98, haptic: .selection))
    }
}

/// The secondary choice under a GoldButton.
struct QuietButton: View {
    enum Style {
        /// A glass pill (the default).
        case glass
        /// Bare text, for a decline like "Not now" or "No thanks".
        case plain
    }

    let title: String
    var style: Style = .glass
    let action: () -> Void

    init(title: String, style: Style = .glass, action: @escaping () -> Void) {
        self.title = title
        self.style = style
        self.action = action
    }

    var body: some View {
        switch style {
        case .glass:
            GlassButton(title: title, action: action)
        case .plain:
            Button(action: action) {
                Text(title)
                    .themeText(.callout)
                    .foregroundColor(Theme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: Theme.Space.tapTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(GoldPressStyle(scale: 0.98, haptic: .selection))
        }
    }
}

// MARK: - Press

/// Sinks under the thumb and springs back on release, with an optional
/// haptic the moment the thumb lands.
struct GoldPressStyle: ButtonStyle {
    enum Haptic {
        case off
        /// `Haptics.selection()`, for secondary buttons and chips.
        case selection
        /// `Haptics.confirm()`, for primary buttons.
        case confirm
    }

    var scale: CGFloat = 0.97
    var haptic: Haptic = .off

    init(scale: CGFloat = 0.97, haptic: Haptic = .off) {
        self.scale = scale
        self.haptic = haptic
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .brightness(configuration.isPressed ? -0.03 : 0)
            .animation(Theme.Motion.press, value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                guard pressed else { return }
                switch haptic {
                case .off: break
                case .selection: Haptics.selection()
                case .confirm: Haptics.confirm()
                }
            }
    }
}

// MARK: - Shimmer

/// A slow, faint band of light that sweeps across a gold surface every few
/// seconds. Off under Reduce Motion.
struct GoldShimmer: ViewModifier {
    var active: Bool = true
    @State private var phase: CGFloat = -1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(active: Bool = true) {
        self.active = active
    }

    func body(content: Content) -> some View {
        content.overlay(
            GeometryReader { geo in
                LinearGradient(colors: [.clear, Color.white.opacity(0.28), .clear],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: geo.size.width * 0.35)
                    .rotationEffect(.degrees(20))
                    .offset(x: phase * geo.size.width * 1.4)
                    .blendMode(.plusLighter)
            }
            .mask(content)
            .allowsHitTesting(false)
            .opacity(reduceMotion || !active ? 0 : 1)
            .accessibilityHidden(true)
        )
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.2).delay(2.0).repeatForever(autoreverses: false)) { phase = 1.2 }
        }
    }
}

extension View {
    func goldShimmer() -> some View { modifier(GoldShimmer()) }
}

//
//  CuedScroll.swift
//  TakeItCaptive
//
//  The scroll area for a screen of text with buttons pinned under it.
//

import SwiftUI

/// The space above the content shrinks before anything has to scroll. When it
/// still doesn't fit, the bottom edge fades and a small chevron says there is
/// more below, so nothing hides behind the buttons unannounced.
///
///     CuedScroll { ... }
///         .pinnedActions { GoldButton(...) }
///
/// It sets the side margins and the space above and below the content; don't
/// add them again. `centered` holds the content in the middle of the screen
/// while it fits. `top` is the most space above the first line.
struct CuedScroll<Content: View>: View {
    let alignment: HorizontalAlignment
    let spacing: CGFloat
    let centered: Bool
    let top: CGFloat
    /// The chevron stays hidden until the screen is ready to be read.
    let cueVisible: Bool
    @ViewBuilder let content: () -> Content

    /// Height of the scroll area, and of the content without its padding.
    @State private var viewportHeight: CGFloat = 0
    @State private var contentHeight: CGFloat = 0
    /// Bottom edge of the content as it scrolls, in the scroll area's space.
    @State private var contentBottom: CGFloat = 0

    /// The chevron waits for the content to fade in, so it never points at
    /// an empty screen.
    @State private var contentSettled = false

    private let bottomPadding = Theme.Space.l
    private let scrollSpace = "cuedScroll"

    init(alignment: HorizontalAlignment = .leading, spacing: CGFloat = Theme.Space.l,
         centered: Bool = false, top: CGFloat = Theme.Space.xxxl + Theme.Space.xl,
         cueVisible: Bool = true, @ViewBuilder content: @escaping () -> Content) {
        self.alignment = alignment
        self.spacing = spacing
        self.centered = centered
        self.top = top
        self.cueVisible = cueVisible
        self.content = content
    }

    private var topPadding: CGFloat {
        if centered { return bottomPadding }
        guard viewportHeight > 0, contentHeight > 0 else { return top }
        return min(top,
                   max(Theme.Space.l, viewportHeight - contentHeight - bottomPadding))
    }

    private var hasMoreBelow: Bool {
        viewportHeight > 0 && contentBottom > viewportHeight + 8
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: alignment, spacing: spacing) {
                content()
            }
            .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(scrollSpace)).maxY } action: { contentBottom = $0 }
            .padding(.horizontal, Theme.Space.screen)
            .padding(.top, topPadding)
            .padding(.bottom, bottomPadding)
            .frame(minHeight: centered ? viewportHeight : nil)
        }
        .scrollBounceBehavior(.basedOnSize)
        .coordinateSpace(.named(scrollSpace))
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewportHeight = $0 }
        .mask {
            VStack(spacing: 0) {
                Color.black
                // Clear by two thirds down, so the chevron has room.
                LinearGradient(stops: [.init(color: .black, location: 0),
                                       .init(color: .black.opacity(hasMoreBelow ? 0 : 1), location: 0.65)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: 72)
            }
            // Keep content visible as it scrolls up under the status bar.
            .padding(.top, -200)
        }
        .overlay(alignment: .bottom) {
            Image(systemName: "chevron.compact.down")
                .font(.system(size: 24, weight: .semibold))
                .foregroundColor(Theme.Colors.goldText)
                .padding(.bottom, 6)
                .opacity(hasMoreBelow && contentSettled && cueVisible ? 1 : 0)
                .animation(.easeOut(duration: 0.4), value: contentSettled && cueVisible)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .animation(.easeOut(duration: 0.25), value: hasMoreBelow)
        .task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            contentSettled = true
        }
    }
}

// MARK: - Small iPhones

extension View {
    /// True on the shortest iPhones (the SE), where a screen with the mic
    /// tightens so both spoken lines stay above it.
    func readsCompactHeight(_ compact: Binding<Bool>) -> some View {
        onGeometryChange(for: Bool.self) { $0.size.height < 660 } action: { compact.wrappedValue = $0 }
    }
}

//
//  Surfaces.swift
//  TakeItCaptive
//
//  Glass. On iOS 26 every surface is Liquid Glass (`glassEffect(_:in:)`);
//  on iOS 17 and 18 it is frosted navy glass: an ultra-thin material, a navy
//  tint, a hairline of light along the top edge and a soft shadow.
//
//      content.padding(Theme.Space.card).premiumGlass()               // a card
//      label.premiumGlass(in: Capsule(), interactive: true)           // a glass button
//      TextField(...).glassField(isFocused: focused)                  // an input
//      ThemeGlassGroup { ...several glass pieces... }                 // glass that merges
//
//  The Liquid Glass branch only compiles with the iOS 26 SDK (Swift 6.2),
//  so it is fenced with `#if compiler(>=6.2)` as well as `#available`.
//

import SwiftUI

// MARK: - Premium glass

extension View {
    /// A rounded glass surface behind this view.
    /// - Parameters:
    ///   - cornerRadius: Theme.Radius.large for cards, .medium for rows and fields.
    ///   - tint: a color washed into the glass (default: a faint navy). Pass
    ///     `Theme.Colors.gold.opacity(0.25)` for a selected state.
    ///   - interactive: on iOS 26 the glass reacts to touch (for buttons and rows).
    func premiumGlass(cornerRadius: CGFloat = Theme.Radius.large,
                      tint: Color? = nil,
                      interactive: Bool = false) -> some View {
        modifier(PremiumGlassModifier(shape: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous),
                                      tint: tint,
                                      interactive: interactive))
    }

    /// The same glass in any insettable shape (`Capsule()`, `Circle()`).
    func premiumGlass<S: InsettableShape>(in shape: S,
                                          tint: Color? = nil,
                                          interactive: Bool = false) -> some View {
        modifier(PremiumGlassModifier(shape: shape, tint: tint, interactive: interactive))
    }
}

struct PremiumGlassModifier<S: InsettableShape>: ViewModifier {
    let shape: S
    let tint: Color?
    let interactive: Bool

    init(shape: S, tint: Color?, interactive: Bool) {
        self.shape = shape
        self.tint = tint
        self.interactive = interactive
    }

    @ViewBuilder
    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            liquid(content)
        } else {
            frosted(content)
        }
        #else
        frosted(content)
        #endif
    }

    #if compiler(>=6.2)
    @available(iOS 26.0, *)
    private func liquid(_ content: Content) -> some View {
        let glassTint = tint ?? Theme.Colors.navy.opacity(0.35)
        let glass = Glass.regular.tint(glassTint).interactive(interactive)
        return content
            .glassEffect(glass, in: shape)
    }
    #endif

    /// iOS 17 and 18: frosted navy glass.
    private func frosted(_ content: Content) -> some View {
        content
            .background {
                ZStack {
                    // A soft drop shadow under the surface only, never under
                    // the text on it.
                    shape.fill(Color.black.opacity(0.3))
                        .blur(radius: 16)
                        .offset(y: 10)
                    shape.fill(.ultraThinMaterial)
                    shape.fill(Theme.Colors.nightRaised.opacity(0.62))
                    if let tint {
                        shape.fill(tint)
                    }
                    // A whisper of light from the top, so the glass has a face.
                    shape.fill(LinearGradient(colors: [Color.white.opacity(0.06), .clear],
                                              startPoint: .top, endPoint: .center))
                }
                // The material follows the color scheme; the app is always navy.
                .environment(\.colorScheme, .dark)
            }
            .overlay {
                shape.strokeBorder(Theme.Gradients.cardEdge, lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }
}

// MARK: - Glass group

/// Groups glass pieces so that, on iOS 26, they render together and merge
/// as they near each other (a `GlassEffectContainer`). Before iOS 26 it is
/// a plain wrapper.
struct ThemeGlassGroup<Content: View>: View {
    let spacing: CGFloat?
    let content: Content

    init(spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing ?? Theme.Space.l) {
                content
            }
        } else {
            content
        }
        #else
        content
        #endif
    }
}

// MARK: - Glass field

extension View {
    /// A text input on glass: field type, padding, a hairline edge, and a gold
    /// ring and glow while focused. Use on `TextField` and `TextEditor`.
    ///
    ///     TextField("", text: $name, prompt: Text("Name").foregroundColor(Theme.Colors.muted))
    ///         .focused($focused)
    ///         .glassField(isFocused: focused)
    func glassField(isFocused: Bool = false,
                    cornerRadius: CGFloat = Theme.Radius.medium) -> some View {
        modifier(GlassFieldModifier(isFocused: isFocused, cornerRadius: cornerRadius))
    }
}

struct GlassFieldModifier: ViewModifier {
    let isFocused: Bool
    let cornerRadius: CGFloat

    init(isFocused: Bool, cornerRadius: CGFloat) {
        self.isFocused = isFocused
        self.cornerRadius = cornerRadius
    }

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return content
            .font(ThemeTextStyle.bodyEmphasis.font)
            .foregroundColor(Theme.Colors.textPrimary)
            .tint(Theme.Colors.gold)
            .padding(.horizontal, Theme.Space.card)
            .padding(.vertical, Theme.Space.s)
            .frame(minHeight: Theme.Space.control)
            .premiumGlass(cornerRadius: cornerRadius)
            .overlay {
                shape.strokeBorder(Theme.Colors.gold.opacity(isFocused ? 0.7 : 0), lineWidth: 1.2)
                    .allowsHitTesting(false)
            }
            .background {
                GoldHalo(shape: shape, strength: isFocused ? 0.45 : 0)
            }
            .animation(.easeOut(duration: 0.25), value: isFocused)
    }
}

/// The same look as a `TextFieldStyle`, for `.textFieldStyle(GlassTextFieldStyle())`.
/// It has no focus state of its own; for the gold focus ring use
/// `.glassField(isFocused:)` instead.
struct GlassTextFieldStyle: TextFieldStyle {
    var cornerRadius: CGFloat = Theme.Radius.medium

    init(cornerRadius: CGFloat = Theme.Radius.medium) {
        self.cornerRadius = cornerRadius
    }

    // swiftlint:disable:next identifier_name
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration.glassField(isFocused: false, cornerRadius: cornerRadius)
    }
}

// MARK: - Selectable glass

extension View {
    /// Glass for something the person picks (an option row, a chip): plain
    /// glass at rest; once selected, a gold wash, a gold ring and a soft gold
    /// glow. Pair with `Haptics.selection()` or `Haptics.confirm()`.
    func selectableGlass(isSelected: Bool,
                         cornerRadius: CGFloat = Theme.Radius.medium) -> some View {
        modifier(SelectableGlassModifier(isSelected: isSelected, cornerRadius: cornerRadius))
    }
}

struct SelectableGlassModifier: ViewModifier {
    let isSelected: Bool
    let cornerRadius: CGFloat

    init(isSelected: Bool, cornerRadius: CGFloat) {
        self.isSelected = isSelected
        self.cornerRadius = cornerRadius
    }

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return content
            .premiumGlass(cornerRadius: cornerRadius,
                          tint: isSelected ? Theme.Colors.gold.opacity(0.22) : nil,
                          interactive: true)
            .overlay {
                shape.strokeBorder(Theme.Colors.gold.opacity(isSelected ? 0.9 : 0), lineWidth: 1.5)
                    .allowsHitTesting(false)
            }
            .background {
                GoldHalo(shape: shape, strength: isSelected ? 0.6 : 0)
            }
            .animation(Theme.Motion.select, value: isSelected)
    }
}

/// A soft gold glow around a shape's edge, drawn behind it, so the glow
/// never blurs the text on top.
struct GoldHalo<S: Shape>: View {
    let shape: S
    /// 0 for none, about 0.5 for a focused or selected glow.
    let strength: Double

    init(shape: S, strength: Double) {
        self.shape = shape
        self.strength = strength
    }

    var body: some View {
        shape
            .stroke(Theme.Colors.gold.opacity(strength), lineWidth: 6)
            .blur(radius: 10)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

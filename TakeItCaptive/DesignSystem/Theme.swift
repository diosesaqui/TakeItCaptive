//
//  Theme.swift
//  TakeItCaptive
//
//  The design system, lifted from SpeakLife's inheritance onboarding
//  (InheritanceStyle) and moved onto Take It Captive's own palette: a deep
//  violet-night canvas with SpeakLife gold as the one accent, for the counter,
//  the Speak it button and the declaration.
//
//  Type: Playfair Display for verses, Poppins for UI and declarations, both
//  scaled with Dynamic Type through `Font.custom(_:size:relativeTo:)`.
//  The fonts ship in Resources/Fonts (from Google Fonts, SIL Open Font
//  License; license texts beside them) and are listed under UIAppFonts
//  in Info.plist: Poppins Regular, Medium, SemiBold and Bold, and Playfair
//  Display as one variable font (weights 400 to 900). If a font ever fails to
//  load, verses fall back to Georgia and UI text to the system font.
//

import SwiftUI
import UIKit

enum Theme {

    // MARK: Colors

    enum Colors {
        /// Deep violet-night, the app's canvas.
        static let night = Theme.rgb(0x120B26)
        /// Cards, fields and sheets sitting on the canvas.
        static let nightRaised = Theme.rgb(0x1E1538)
        /// SpeakLife gold #F5B742: the one accent.
        static let gold = Theme.rgb(0xF5B742)
        /// Gold for large quiet surfaces and pressed states.
        static let goldDim = Theme.rgb(0xB8862F)
        static let textPrimary = Color.white.opacity(0.96)
        /// 70% white on night clears 4.5:1 at body sizes.
        static let textSecondary = Color.white.opacity(0.70)
        /// The thought link in the mark: muted violet-grey, drawn at ~45%.
        static let chainGrey = Theme.rgb(0x9A92B8)

        // Supporting tones, used by the design-system components.
        static let goldLight = Theme.rgb(0xFFE3A1)
        static let goldDeep = Theme.rgb(0xD8951F)
        /// Gold for small text on night, a touch lighter so it stays legible.
        static let goldText = Theme.rgb(0xF7C96E)
        /// Dark text on a gold surface.
        static let ink = Theme.rgb(0x1A1205)
        static let nightDeep = Theme.rgb(0x07040F)
        static let cardTop = Theme.rgb(0x241A42)
        static let cardBottom = Theme.rgb(0x18112E)
        static let hairline = Color.white.opacity(0.10)
        static let muted = Color.white.opacity(0.58)
    }

    // MARK: Gradients

    enum Gradients {
        static let goldFill = LinearGradient(colors: [Colors.goldLight, Colors.gold, Colors.goldDeep],
                                             startPoint: .top, endPoint: .bottom)
        static let goldText = LinearGradient(colors: [Theme.rgb(0xFFF0C2), Colors.gold, Theme.rgb(0xC9851A)],
                                             startPoint: .top, endPoint: .bottom)
        static let card = LinearGradient(colors: [Colors.cardTop, Colors.cardBottom],
                                         startPoint: .top, endPoint: .bottom)
        /// Deep violet at the top to near-black at the bottom (the icon's background).
        static let night = LinearGradient(colors: [Theme.rgb(0x1C1240), Colors.night, Colors.nightDeep],
                                          startPoint: .top, endPoint: .bottom)
        static let cardEdge = LinearGradient(colors: [Color.white.opacity(0.16), Color.white.opacity(0.04)],
                                             startPoint: .top, endPoint: .bottom)
    }

    // MARK: Fonts

    enum Fonts {
        private static let playfairRegular = "PlayfairDisplay-Regular"
        private static let hasPlayfair = UIFont(name: "PlayfairDisplay-Regular", size: 12) != nil
        private static let hasPoppins = UIFont(name: "Poppins-Regular", size: 12) != nil

        /// Verses: Playfair Display, falling back to a system serif.
        static func verse(_ size: CGFloat) -> Font {
            .custom(hasPlayfair ? playfairRegular : "Georgia", size: size, relativeTo: textStyle(for: size))
        }

        /// Verse headlines and the wordmark: Playfair Display semibold.
        static func verseEmphasis(_ size: CGFloat) -> Font {
            if hasPlayfair {
                // Playfair Display ships as a variable font, so the weight
                // axis gives the semibold.
                return .custom(playfairRegular, size: size, relativeTo: textStyle(for: size))
                    .weight(.semibold)
            }
            return .custom("Georgia-Bold", size: size, relativeTo: textStyle(for: size))
        }

        /// UI text: Poppins, falling back to the system font at the same weight.
        static func ui(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
            let font = Font.custom(poppinsName(for: weight), size: size, relativeTo: textStyle(for: size))
            // With Poppins missing, Font.custom gives the system font; give it the weight.
            return hasPoppins ? font : font.weight(weight)
        }

        /// Declarations: Poppins semibold, the line you stand up and say.
        static func declaration(_ size: CGFloat) -> Font {
            ui(size, weight: .semibold)
        }

        private static func poppinsName(for weight: Font.Weight) -> String {
            switch weight {
            case .bold, .heavy, .black: return "Poppins-Bold"
            case .semibold: return "Poppins-SemiBold"
            case .medium: return "Poppins-Medium"
            default: return "Poppins-Regular"
            }
        }

        /// The Dynamic Type style a size scales with.
        private static func textStyle(for size: CGFloat) -> Font.TextStyle {
            switch size {
            case ..<12: return .caption2
            case ..<13: return .caption
            case ..<15: return .footnote
            case ..<16: return .subheadline
            case ..<18: return .body
            case ..<21: return .title3
            case ..<25: return .title2
            case ..<31: return .title
            default: return .largeTitle
            }
        }
    }

    /// A color from a 0xRRGGBB literal. Kept on Theme (not a `Color(hex:)`
    /// extension) so it can never clash with another file's helper.
    static func rgb(_ hex: UInt32, opacity: Double = 1) -> Color {
        Color(.sRGB,
              red: Double((hex >> 16) & 0xFF) / 255,
              green: Double((hex >> 8) & 0xFF) / 255,
              blue: Double(hex & 0xFF) / 255,
              opacity: opacity)
    }
}

// MARK: - Background

/// The violet-night canvas with a soft gold glow from the top, the way the
/// inheritance arm glows over black.
struct ThemeBackground: View {
    var glow: Double = 1

    var body: some View {
        ZStack(alignment: .top) {
            Theme.Gradients.night
            GeometryReader { geo in
                Ellipse()
                    .fill(RadialGradient(colors: [Theme.Colors.gold.opacity(0.26 * glow),
                                                  Theme.rgb(0x6B3FA0).opacity(0.18 * glow),
                                                  .clear],
                                         center: .center, startRadius: 0,
                                         endRadius: geo.size.width * 0.8))
                    .frame(width: geo.size.width * 1.4, height: 560)
                    .position(x: geo.size.width / 2, y: 30)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

// MARK: - Card

extension View {
    /// The raised night card with a hairline of light along its top edge.
    func themeCard(cornerRadius: CGFloat = 24) -> some View {
        self
            .background(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Theme.Gradients.card))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(Theme.Gradients.cardEdge, lineWidth: 1))
            .shadow(color: .black.opacity(0.45), radius: 16, y: 8)
    }

    /// Fade and rise in once `visible` flips, after `delay`. Reduce Motion
    /// keeps the fade and drops the rise.
    func themeAppear(_ visible: Bool, delay: Double = 0) -> some View {
        modifier(ThemeAppear(visible: visible, delay: delay))
    }
}

private struct ThemeAppear: ViewModifier {
    let visible: Bool
    let delay: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(visible: Bool, delay: Double) {
        self.visible = visible
        self.delay = delay
    }

    func body(content: Content) -> some View {
        content
            .opacity(visible ? 1 : 0)
            .offset(y: visible || reduceMotion ? 0 : 8)
            .animation(.easeOut(duration: 0.6).delay(delay), value: visible)
    }
}

/// Small caps label in gold above a card or a verse ("IT IS WRITTEN").
struct ThemeEyebrow: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(Theme.Fonts.ui(12, weight: .semibold))
            .kerning(1.4)
            .foregroundColor(Theme.Colors.goldText)
    }
}

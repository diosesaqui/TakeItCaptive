//
//  Theme.swift
//  TakeItCaptive
//
//  The design system's tokens: color, gradients, fonts, spacing, radii and
//  motion, matched to the app icon (a gold speech bubble over a soft blue
//  thought cloud on deep navy). SpeakLife gold #F5B742 is the one accent:
//  the counter, the Speak it button and the declaration. Everything else is
//  navy, cloud blue and white.
//
//  Type: Playfair Display for verses and big editorial headlines, Poppins
//  for UI, both scaled with Dynamic Type through
//  `Font.custom(_:size:relativeTo:)`. Prefer the named styles in
//  Typography.swift (`.themeText(.body)`) over raw sizes.
//  The fonts ship in Resources/Fonts (from Google Fonts, SIL Open Font
//  License; license texts beside them) and are listed under UIAppFonts
//  in Info.plist: Poppins Regular, Medium, SemiBold and Bold, and Playfair
//  Display as one variable font (weights 400 to 900). If a font ever fails to
//  load, verses fall back to Georgia and UI text to the system font.
//
//  See DESIGN.md beside this file for when to use what.
//

import SwiftUI
import UIKit

enum Theme {

    // MARK: Colors

    enum Colors {
        // Navy scale, darkest to lightest.

        /// The very bottom of the canvas gradient.
        static let nightDeep = Theme.rgb(0x020822)
        /// Deep navy, the app's canvas.
        static let night = Theme.rgb(0x050E3D)
        /// The icon's own navy, for the top of the canvas and large fills.
        static let navy = Theme.rgb(0x06175C)
        /// Cards, fields, tracks and sheets sitting on the canvas.
        static let nightRaised = Theme.rgb(0x0C1B57)
        /// A raised surface one step lighter (selected rows, inner wells).
        static let surface = Theme.rgb(0x15276B)

        // Gold, the one accent.

        /// SpeakLife gold #F5B742: the counter, the Speak it button, the declaration.
        static let gold = Theme.rgb(0xF5B742)
        /// Gold for large quiet surfaces, tracks and pressed states.
        static let goldDim = Theme.rgb(0xB9842E)
        /// The pale highlight at the top of a gold surface.
        static let goldLight = Theme.rgb(0xFFE3A1)
        /// The icon bubble's warm lower edge (#F29533).
        static let goldDeep = Theme.rgb(0xF29533)
        /// Gold for small text on navy, a touch lighter so it stays legible.
        static let goldText = Theme.rgb(0xF9CC72)
        /// The icon bubble's top (#FEC249).
        static let bubbleGold = Theme.rgb(0xFEC249)
        /// The icon bubble's deepest shade (#FE9706).
        static let bubbleOrange = Theme.rgb(0xFE9706)
        /// Navy text on a gold surface.
        static let ink = Theme.rgb(0x0A1547)

        // Cloud blue, the thought.

        /// The icon's thought cloud (#5270BF).
        static let cloud = Theme.rgb(0x5270BF)
        /// The cloud's highlight (#8EBEE5).
        static let cloudLight = Theme.rgb(0x8EBEE5)
        /// The thought, a muted cloud blue: an intrusive thought's text, the
        /// "thought" labels. Legible on navy at 16 pt and up. Kept under its
        /// old name; `thought` is the same color.
        static let chainGrey = Theme.rgb(0x93A8DA)
        static let thought = Theme.rgb(0x93A8DA)

        // Text on navy. All clear WCAG AA on `night` and `nightRaised`.

        /// Headlines and body.
        static let textPrimary = Theme.rgb(0xF4F6FF)
        /// Supporting copy (about 10:1 on night).
        static let textSecondary = Theme.rgb(0xB8C2E6)
        /// Placeholders, captions, struck-through lies (about 6:1 on night).
        static let muted = Theme.rgb(0x8A96C4)

        // Strokes and fills.

        /// The 1 pt edge on glass, cards and fields.
        static let hairline = Color.white.opacity(0.12)
        /// A stronger edge for focused or selected states.
        static let hairlineStrong = Color.white.opacity(0.22)
        /// Card gradient, top and bottom (pre-iOS 26 surfaces).
        static let cardTop = Theme.rgb(0x11225F)
        static let cardBottom = Theme.rgb(0x0A1748)
    }

    // MARK: Gradients

    enum Gradients {
        /// The gold button and any gold surface: the icon bubble, #FEC249 to #F29533.
        static let goldFill = LinearGradient(colors: [Colors.bubbleGold, Colors.gold, Colors.goldDeep],
                                             startPoint: .top, endPoint: .bottom)
        /// Gold text (the counter, the declaration): a pale top shading to amber.
        static let goldText = LinearGradient(colors: [Colors.goldLight, Colors.bubbleGold, Colors.goldDeep],
                                             startPoint: .top, endPoint: .bottom)
        /// The cloud in the mark and any cloud-blue fill.
        static let cloud = LinearGradient(colors: [Colors.cloudLight, Colors.cloud],
                                          startPoint: .topLeading, endPoint: .bottomTrailing)
        static let card = LinearGradient(colors: [Colors.cardTop, Colors.cardBottom],
                                         startPoint: .top, endPoint: .bottom)
        /// The canvas: the icon's navy at the top to near-black navy at the bottom.
        static let night = LinearGradient(colors: [Theme.rgb(0x0A1D66), Colors.navy, Colors.night, Colors.nightDeep],
                                          startPoint: .top, endPoint: .bottom)
        /// The hairline of light along the top edge of a card or glass surface.
        static let cardEdge = LinearGradient(colors: [Color.white.opacity(0.22), Color.white.opacity(0.05)],
                                             startPoint: .top, endPoint: .bottom)
    }

    // MARK: Spacing (8 pt grid, with 4 and 12 for tight spots)

    enum Space {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let s: CGFloat = 12
        static let m: CGFloat = 16
        static let l: CGFloat = 24
        static let xl: CGFloat = 32
        static let xxl: CGFloat = 40
        static let xxxl: CGFloat = 56
        /// Left and right margin of every screen.
        static let screen: CGFloat = 24
        /// Gap under a pinned bottom button, above the home indicator.
        static let screenBottom: CGFloat = 24
        /// Inner padding of a card.
        static let card: CGFloat = 20
        /// Height of a primary button, a field or an option row.
        static let control: CGFloat = 56
        /// Minimum tap target.
        static let tapTarget: CGFloat = 44
    }

    // MARK: Corner radii (always drawn with `.continuous` corners)

    enum Radius {
        /// Chips, small wells, thumbnails.
        static let small: CGFloat = 12
        /// Fields, option rows, inner cards.
        static let medium: CGFloat = 18
        /// Cards and sheets.
        static let large: CGFloat = 24
        /// Hero cards.
        static let xLarge: CGFloat = 32
        /// Fully round ends. Where a shape is taken, prefer `Capsule()`.
        static let pill: CGFloat = 999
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

        /// Verse headlines, editorial headlines and the wordmark: Playfair Display semibold.
        static func verseEmphasis(_ size: CGFloat) -> Font {
            if hasPlayfair {
                // Playfair Display ships as a variable font, so the weight
                // axis gives the semibold.
                return .custom(playfairRegular, size: size, relativeTo: textStyle(for: size))
                    .weight(.semibold)
            }
            return .custom("Georgia-Bold", size: size, relativeTo: textStyle(for: size))
        }

        /// Big editorial headlines (the same face as `verseEmphasis`).
        static func display(_ size: CGFloat) -> Font {
            verseEmphasis(size)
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
        static func textStyle(for size: CGFloat) -> Font.TextStyle {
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

    // MARK: Motion

    enum Motion {
        /// Things arriving on screen.
        static let appear = Animation.spring(response: 0.7, dampingFraction: 0.86)
        /// A press sinking and springing back.
        static let press = Animation.spring(response: 0.28, dampingFraction: 0.62)
        /// A selection changing (a row lighting up, a chip toggling).
        static let select = Animation.spring(response: 0.32, dampingFraction: 0.72)
        /// A moment of weight (the mark locking, the capture).
        static let land = Animation.spring(response: 0.6, dampingFraction: 0.58)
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

/// The canvas. Kept for existing call sites; it now draws `PremiumBackground`
/// (navy depth, slowly drifting light, film grain). New screens use
/// `.premiumBackground()`.
struct ThemeBackground: View {
    var glow: Double = 1

    var body: some View {
        PremiumBackground(glow: glow)
    }
}

// MARK: - Card

extension View {
    /// A card: Liquid Glass on iOS 26, frosted navy glass before it.
    /// Pad the content first (`Theme.Space.card`).
    func themeCard(cornerRadius: CGFloat = Theme.Radius.large) -> some View {
        premiumGlass(cornerRadius: cornerRadius)
    }

    /// Fade, rise and sharpen in once `visible` flips, after `delay`, on a
    /// gentle spring. Reduce Motion keeps a plain fade.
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
            .offset(y: visible || reduceMotion ? 0 : 14)
            .blur(radius: visible || reduceMotion ? 0 : 6)
            .animation(reduceMotion
                       ? Animation.easeOut(duration: 0.4).delay(delay)
                       : Theme.Motion.appear.delay(delay),
                       value: visible)
    }
}

/// Small caps label in gold above a card or a verse ("IT IS WRITTEN").
struct ThemeEyebrow: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .themeText(.eyebrow)
            .foregroundColor(Theme.Colors.goldText)
    }
}

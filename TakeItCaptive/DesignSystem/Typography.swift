//
//  Typography.swift
//  TakeItCaptive
//
//  The type scale. Every piece of text on a screen should be one of these
//  styles, applied with `.themeText(_:)`, which sets the font, the tracking,
//  the line spacing (scaled with Dynamic Type) and, for the eyebrow, caps.
//
//      Text("It is written").themeText(.eyebrow)
//      Text(verse).themeText(.verse)
//
//  Playfair Display carries Scripture and big editorial moments (display,
//  title, verse, verseLarge). Poppins carries everything you read to use the
//  app. Color is not part of a style: pick it from Theme.Colors.
//

import SwiftUI

enum ThemeTextStyle: CaseIterable {
    /// 40 pt Playfair semibold. One per screen at most: the hero line.
    case display
    /// 30 pt Playfair semibold. Screen titles on editorial screens.
    case title
    /// 20 pt Poppins semibold. Questions, section heads, card titles.
    case headline
    /// 16 pt Poppins regular. Reading copy.
    case body
    /// 16 pt Poppins medium. Body that carries the point, option rows, field text.
    case bodyEmphasis
    /// 15 pt Poppins medium. Secondary buttons, supporting lines.
    case callout
    /// 13 pt Poppins regular. Footnotes, legal, timestamps.
    case caption
    /// 12 pt Poppins semibold, tracked caps. The gold label above a card.
    case eyebrow
    /// 17 pt Poppins semibold. Button labels.
    case button
    /// 20 pt Playfair regular. Verses in cards.
    case verse
    /// 26 pt Playfair regular. A verse standing alone on a screen.
    case verseLarge
    /// 24 pt Poppins semibold. The declaration you say out loud.
    case declaration
    /// 56 pt Poppins semibold, tabular figures. The rolling counter.
    case counter

    /// The font, scaled with Dynamic Type.
    var font: Font {
        switch self {
        case .display: return Theme.Fonts.display(size)
        case .title: return Theme.Fonts.display(size)
        case .headline: return Theme.Fonts.ui(size, weight: .semibold)
        case .body: return Theme.Fonts.ui(size)
        case .bodyEmphasis: return Theme.Fonts.ui(size, weight: .medium)
        case .callout: return Theme.Fonts.ui(size, weight: .medium)
        case .caption: return Theme.Fonts.ui(size)
        case .eyebrow: return Theme.Fonts.ui(size, weight: .semibold)
        case .button: return Theme.Fonts.ui(size, weight: .semibold)
        case .verse: return Theme.Fonts.verse(size)
        case .verseLarge: return Theme.Fonts.verse(size)
        case .declaration: return Theme.Fonts.declaration(size)
        case .counter: return Theme.Fonts.ui(size, weight: .semibold).monospacedDigit()
        }
    }

    /// Point size at the default Dynamic Type setting.
    var size: CGFloat {
        switch self {
        case .display: return 40
        case .title: return 30
        case .headline: return 20
        case .body: return 16
        case .bodyEmphasis: return 16
        case .callout: return 15
        case .caption: return 13
        case .eyebrow: return 12
        case .button: return 17
        case .verse: return 20
        case .verseLarge: return 26
        case .declaration: return 24
        case .counter: return 56
        }
    }

    /// Letter spacing in points. Big type is tightened, caps are opened up.
    var tracking: CGFloat {
        switch self {
        case .display: return -0.6
        case .title: return -0.3
        case .headline: return -0.2
        case .body: return 0
        case .bodyEmphasis: return 0
        case .callout: return 0.1
        case .caption: return 0.2
        case .eyebrow: return 1.6
        case .button: return 0.2
        case .verse: return 0.1
        case .verseLarge: return 0
        case .declaration: return -0.3
        case .counter: return -1.2
        }
    }

    /// Extra space between lines, in points at the default size.
    var lineSpacing: CGFloat {
        switch self {
        case .display: return 2
        case .title: return 3
        case .headline: return 3
        case .body: return 6
        case .bodyEmphasis: return 5
        case .callout: return 4
        case .caption: return 3
        case .eyebrow: return 2
        case .button: return 0
        case .verse: return 7
        case .verseLarge: return 8
        case .declaration: return 5
        case .counter: return 0
        }
    }

    var isUppercase: Bool { self == .eyebrow }

    /// The Dynamic Type style the size and line spacing scale with.
    var dynamicTypeStyle: Font.TextStyle {
        Theme.Fonts.textStyle(for: size)
    }
}

extension View {
    /// Applies a named type style: font, tracking, line spacing, and caps for
    /// the eyebrow. Color stays yours to set.
    func themeText(_ style: ThemeTextStyle) -> some View {
        modifier(ThemeTextModifier(style: style))
    }
}

struct ThemeTextModifier: ViewModifier {
    let style: ThemeTextStyle
    @ScaledMetric private var lineSpacing: CGFloat

    init(style: ThemeTextStyle) {
        self.style = style
        _lineSpacing = ScaledMetric(wrappedValue: style.lineSpacing, relativeTo: style.dynamicTypeStyle)
    }

    func body(content: Content) -> some View {
        content
            .font(style.font)
            .tracking(style.tracking)
            .lineSpacing(lineSpacing)
            .textCase(style.isUppercase ? .uppercase : nil)
    }
}

# Take It Captive design system

Built from the app icon (gold speech bubble over a blue thought cloud on navy). Gold is the one accent.

## Color (`Theme.Colors`)
- Canvas: `nightDeep` #020822 < `night` #050E3D < `navy` #06175C. Raised: `nightRaised` #0C1B57, `surface` #15276B.
- Gold, only for the counter, the Speak it button, the declaration and selection: `gold` #F5B742,
  `bubbleGold` #FEC249, `goldDeep` #F29533, `bubbleOrange` #FE9706, `goldLight`, `goldDim`.
  `goldText` for small gold text on navy. `ink` (navy) for text on gold.
- The thought: `cloud` #5270BF, `cloudLight` #8EBEE5, `thought` / `chainGrey` #93A8DA for a lie's text.
- Text: `textPrimary`, `textSecondary` (about 10:1 on night), `muted` (about 6:1). Strokes: `hairline`, `hairlineStrong`.
- Gradients: `goldFill` (gold surfaces), `goldText` (big gold words), `cloud`, `night` (canvas), `cardEdge`.

## Type (`.themeText(_:)`; color stays separate)
| Style | Face | Use |
|---|---|---|
| `display` 40 / `title` 30 | Playfair semibold | One hero line; editorial screen titles |
| `headline` 20 | Poppins semibold | Questions, section and card heads |
| `body` 16 / `bodyEmphasis` 16 | Poppins regular / medium | Reading copy / option rows, fields |
| `callout` 15 / `caption` 13 | Poppins medium / regular | Secondary buttons / footnotes, legal |
| `eyebrow` 12 | Poppins semibold, caps, +1.6 | `ThemeEyebrow("IT IS WRITTEN")` |
| `button` 17 | Poppins semibold | Button labels (GoldButton does it) |
| `verse` 20 / `verseLarge` 26 | Playfair regular | Verse in a card / verse alone |
| `declaration` 24 | Poppins semibold | The line said out loud, gold |
| `counter` 56 | Poppins semibold, tabular | `RollingCounter(font: ThemeTextStyle.counter.font)` |
Sizes scale with Dynamic Type; line spacing scales too. `Theme.Fonts.*` still works for one-offs.

## Space and shape
- `Theme.Space`: xxs 4, xs 8, s 12, m 16, l 24, xl 32, xxl 40, xxxl 56. `screen` 24 side margin,
  `screenBottom` 24, `card` 20 inner padding, `control` 56 button/field/row height, `tapTarget` 44.
- `Theme.Radius`: small 12 (chips), medium 18 (fields, rows), large 24 (cards), xLarge 32, pill (use `Capsule()`).
  Stacks: 8 inside a group, 16 between related items, 24 to 32 between sections.

## Surfaces
- Canvas: `.premiumBackground(glow:)` on every screen's root (navy depth, drifting light, grain).
  Replace `Theme.Colors.night.ignoresSafeArea()`. `ThemeBackground()` already draws it. glow 1 on
  onboarding and paywall, about 0.4 on working screens.
- Glass: `.premiumGlass(cornerRadius:tint:interactive:)` or `.premiumGlass(in: Capsule())`. Liquid Glass
  on iOS 26, frosted navy before. `themeCard()` is glass at radius 24; pad first with `Theme.Space.card`.
- Choices: `.selectableGlass(isSelected:)` (gold wash, ring and glow when picked).
- Inputs: `.glassField(isFocused:)` on TextField/TextEditor (gold ring when focused), or `GlassTextFieldStyle()`.
- Several glass pieces side by side: wrap in `ThemeGlassGroup { }`.

## Buttons
- `GoldButton(title:isLoading:action:)`: the one primary action per screen, pinned bottom, side margin 24.
- Pin bottom buttons with `.pinnedActions { GoldButton(...) }` on the ScrollView (or the GeometryReader
  around it): `.safeAreaInset(edge: .bottom)` with the fade behind, side and bottom margins included.
  Never a ZStack overlay or a VStack under the scroll view: content must always scroll clear of the button.
- `CuedScroll { ... }.pinnedActions { ... }`: a screen of text above pinned buttons. The space above shrinks
  before anything scrolls; if it still doesn't fit, the bottom edge fades and a chevron says there is more.
- `GlassButton(title:systemImage:action:)`: secondary actions. `QuietButton(title:style:action:)`:
  the choice under a GoldButton; `.glass` (default) or `.plain` for a bare "Not now".
- Custom tappables: `.buttonStyle(GoldPressStyle(scale:haptic:))`, haptic `.off`, `.selection`, `.confirm`.

## Haptics (`Haptics.*`, all respect `Haptics.isEnabled` and stay silent in the background)
- `selection()`: typing, chips, toggles, pickers. `confirm()`: primary press, single-choice answer.
- `capture()`: the thought taken captive, once. `warning()`: failure, permission missing.
- `tick()` typewriter and counter steps, `firm()` counter landing, `success()` purchase, `prepare()` before bursts.
- Never stack two on one moment (GoldButton already fires `confirm()` on touch-down).

## Mark and motion
- `CaptiveMark(revealed:glow:haptic:)`: the cloud drifts in, the gold bubble rises in front with a bloom and
  a heavy haptic. `CaptiveLinkMark(locked:)` is the old name (haptic off by default).
- `.themeAppear(visible, delay:)`: spring rise and blur-in; stagger by 0.15 to 0.3 s. `Theme.Motion` has
  `appear`, `press`, `select`, `land`. Everything honors Reduce Motion.

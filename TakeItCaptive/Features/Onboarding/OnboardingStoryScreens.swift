//
//  OnboardingStoryScreens.swift
//  TakeItCaptive
//
//  Acts 1 and 3: the opening beats and the name, then the teaching screens
//  (bad news, Romans 12:2, Matthew 4:1-11, Mark 4:39, 2 Corinthians 10:5,
//  good news, the promise). Lifted from the inheritance arm's intro, name,
//  counter and why screens.
//
//  Every user-facing string is a localization key: a Text literal, or
//  String(localized:) where a component takes a plain String.
//
//  TODO(licensing): the verse wording below is the NIV text SpeakLife's
//  declarationsv10.json carries. It must match the translation Take It
//  Captive licenses (NKJV, NIV or ESV) before launch. Matthew 4:7 and 4:10
//  are cited by reference only until the licensed text is in.
//

import SwiftUI


// MARK: - Layout

/// The onboarding rhythm on the 8-pt grid, shared by every onboarding screen.
enum OnboardingMetrics {
    /// Space above the first line of a teaching or capture screen.
    static let top: CGFloat = Theme.Space.xxxl + Theme.Space.xl
    /// Space between the blocks of a screen (eyebrow, title, copy, card).
    static let section: CGFloat = Theme.Space.l
}

// MARK: - Scaffold

/// Scrolling content with the gold button pinned at the bottom, the layout
/// of the inheritance arm's counter and why screens.
struct OnboardingPage<Content: View>: View {
    let cta: String
    var ctaVisible: Bool = true
    let onNext: () -> Void
    @ViewBuilder let content: () -> Content

    init(cta: String, ctaVisible: Bool = true, onNext: @escaping () -> Void,
         @ViewBuilder content: @escaping () -> Content) {
        self.cta = cta
        self.ctaVisible = ctaVisible
        self.onNext = onNext
        self.content = content
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: OnboardingMetrics.section) {
                    content()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Theme.Space.screen)
                .padding(.top, OnboardingMetrics.top)
                .padding(.bottom, Theme.Space.l)
            }
            .scrollBounceBehavior(.basedOnSize)
            GoldButton(title: cta, action: onNext)
                .padding(.horizontal, Theme.Space.screen)
                .padding(.bottom, Theme.Space.screenBottom)
                .opacity(ctaVisible ? 1 : 0)
                .disabled(!ctaVisible)
                .animation(.easeOut(duration: 0.4), value: ctaVisible)
        }
    }
}

/// An editorial screen title: Playfair, primary text, a header for VoiceOver.
struct OnboardingTitle: View {
    private let text: Text

    /// A literal is a localization key, as with `Text`.
    init(_ key: LocalizedStringKey) { text = Text(key) }

    /// A string that is already localized, shown as is.
    init<S: StringProtocol>(_ string: S) { text = Text(string) }

    var body: some View {
        text
            .themeText(.title)
            .foregroundStyle(Theme.Colors.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A verse in Playfair on a glass card, its reference in gold beneath.
struct OnboardingVerseCard: View {
    let text: String
    let reference: String

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            Text("\u{201C}\(text)\u{201D}")
                .themeText(.verse)
                .foregroundStyle(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            OnboardingReference(reference)
        }
        .padding(Theme.Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .premiumGlass(cornerRadius: Theme.Radius.large)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(text). \(reference)")
    }
}

/// A verse reference: tracked gold caps under a verse.
struct OnboardingReference: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .themeText(.eyebrow)
            .foregroundStyle(Theme.Colors.goldText)
    }
}

/// Verse texts, from SpeakLife's declarationsv10.json (NIV).
enum OnboardingScripture {
    static let romans12v2 = "Do not conform to the pattern of this world, but be transformed by the renewing of your mind."
    static let matthew4v4 = "Man shall not live on bread alone, but on every word that comes from the mouth of God."
    static let mark4v39 = "He got up, rebuked the wind and said to the waves, \u{2018}Quiet! Be still!\u{2019} Then the wind died down and it was completely calm."
    static let corinthians10v5 = "We demolish arguments and every pretension that sets itself up against the knowledge of God, and we take captive every thought to make it obedient to Christ."
}

// MARK: - Act 1: intro

struct OnboardingIntroScreen: View {
    let beat: Int
    let lines: [String]
    let onTap: () -> Void

    @State private var revealed: Bool
    @State private var breathe = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(beat: Int, lines: [String], onTap: @escaping () -> Void) {
        self.beat = beat
        self.lines = lines
        self.onTap = onTap
        // Already on the last beat when shown: the mark sits revealed, and
        // silent, since nothing is landing.
        _revealed = State(initialValue: beat >= lines.count - 1)
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ZStack {
                    TypewriterText(lines[min(beat, lines.count - 1)], charactersPerSecond: 28, delay: 0.25)
                        .themeText(.title)
                        .foregroundColor(Theme.Colors.textPrimary)
                        .multilineTextAlignment(.center)
                        .id(beat)
                        .transition(.opacity)
                        .accessibilityAddTraits(.isHeader)
                }
                .padding(.horizontal, Theme.Space.screen)
                .frame(width: geo.size.width)
                .position(x: geo.size.width / 2, y: geo.size.height * 0.24)

                // The thought cloud waits; on the last line the gold bubble
                // rises in front of it with a bloom. The mark fires the one
                // heavy haptic as it lands; this screen fires none of its own.
                CaptiveMark(revealed: revealed, glow: true, haptic: true)
                    .frame(width: 192, height: 192)
                    .position(x: geo.size.width / 2, y: geo.size.height * 0.52)

                Button(action: tap) {
                    Text("Tap to continue")
                        .themeText(.eyebrow)
                        .foregroundStyle(Theme.Colors.goldText)
                        .opacity(breathe ? 1 : 0.55)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: Theme.Space.control)
                        .contentShape(Capsule())
                        .premiumGlass(in: Capsule(), interactive: true)
                }
                .buttonStyle(GoldPressStyle(scale: 0.98))
                .accessibilityLabel("Continue")
                .padding(.horizontal, Theme.Space.screen)
                .frame(width: geo.size.width)
                .position(x: geo.size.width / 2,
                          y: geo.size.height - Theme.Space.screenBottom - Theme.Space.control / 2)
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: tap)
        }
        .animation(.easeInOut(duration: 0.5), value: beat)
        .onAppear {
            guard !reduceMotion else { breathe = true; return }
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) { breathe = true }
        }
        // On the last line the bubble rises in front of the cloud.
        .onChange(of: beat) { _, newBeat in
            guard newBeat >= lines.count - 1, !revealed else { return }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 450_000_000)
                revealed = true
            }
        }
    }

    /// A light tick under the thumb, then the next beat.
    private func tap() {
        Haptics.selection()
        onTap()
    }
}

// MARK: - Act 1: name

struct OnboardingNameScreen: View {
    @Binding var name: String
    let onContinue: () -> Void

    @FocusState private var focused: Bool
    @State private var visible = false

    init(name: Binding<String>, onContinue: @escaping () -> Void) {
        _name = name
        self.onContinue = onContinue
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    ChatHeaderMark()
                    TypewriterText(String(localized: "I'll help you answer the thoughts that keep coming back."), delay: 0.3)
                        .themeText(.bodyEmphasis)
                        .foregroundColor(Theme.Colors.textSecondary)
                    TypewriterText(String(localized: "First, what's your name?"), delay: 1.6)
                        .themeText(.headline)
                        .foregroundColor(Theme.Colors.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    TextField("", text: $name, prompt: Text("Name").foregroundColor(Theme.Colors.muted))
                        .textContentType(.givenName)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .submitLabel(.continue)
                        .focused($focused)
                        .onSubmit(onContinue)
                        .glassField(isFocused: focused)
                        .onChange(of: name) { _, _ in Haptics.selection() }
                        .accessibilityLabel("Your first name")
                        .padding(.top, Theme.Space.xs)
                        .themeAppear(visible, delay: 2.2)
                }
                .padding(.horizontal, Theme.Space.screen)
                .padding(.bottom, Theme.Space.xl)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)

            GoldButton(title: String(localized: "Continue"), action: onContinue)
                .padding(.horizontal, Theme.Space.screen)
                .padding(.bottom, Theme.Space.screenBottom)
                .themeAppear(visible, delay: 2.5)
        }
        .task {
            visible = true
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            if Task.isCancelled { return }
            focused = true
        }
    }
}

// MARK: - Act 3: the counters

/// A rolling number like `RollingCounter`, with two things the pain and
/// good-news ledgers need: one decimal place ("5.8"), and a landing haptic
/// of the screen's choosing (heavy for the bad news, firm for the good).
/// The first value shows as is; every later change rolls there with a soft
/// tick per step, then lands once. Reduce Motion jumps straight there.
struct OnboardingRollingNumber: View {
    enum Landing { case firm, heavy }

    let value: Double
    /// 0 or 1. The number rolls in steps of 1 or 0.1 to match.
    let fractionDigits: Int
    let font: Font
    let landing: Landing
    /// What VoiceOver reads, already localized: "3 hours a day".
    let accessibilityText: String
    let onLanded: () -> Void

    @State private var shown: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(value: Double, fractionDigits: Int, font: Font, landing: Landing,
         accessibilityText: String, onLanded: @escaping () -> Void) {
        self.value = value
        self.fractionDigits = max(0, min(fractionDigits, 1))
        self.font = font
        self.landing = landing
        self.accessibilityText = accessibilityText
        self.onLanded = onLanded
    }

    private var scale: Double { fractionDigits > 0 ? 10 : 1 }
    private var target: Int { Int((value * scale).rounded()) }

    var body: some View {
        let current = shown ?? target
        let display = Double(current) / scale
        Text(display.formatted(.number.precision(.fractionLength(0...fractionDigits))))
            .font(font)
            .monospacedDigit()
            .contentTransition(.numericText(value: display))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
            .task(id: target) { await roll(to: target) }
    }

    @MainActor
    private func roll(to target: Int) async {
        guard let start = shown else {
            shown = target
            return
        }
        guard start != target else { return }
        if reduceMotion {
            shown = target
            land()
            return
        }
        let distance = abs(target - start)
        let direction = target > start ? 1 : -1
        let step = max(1, distance / 40)
        let steps = max(1, distance / step)
        // About 1.6 seconds in all, 40 to 400 ms a step, so "3 hours"
        // ticks up rather than waiting and jumping.
        let stepNanos = UInt64(min(400, max(40, 1600 / steps))) * 1_000_000
        Haptics.prepare()
        var current = start
        while current != target {
            try? await Task.sleep(nanoseconds: stepNanos)
            if Task.isCancelled { return }
            let next = current + direction * step
            current = direction > 0 ? min(next, target) : max(next, target)
            withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) { shown = current }
            Haptics.tick()
        }
        land()
    }

    /// One landing haptic, never stacked with another.
    @MainActor
    private func land() {
        switch landing {
        case .firm: Haptics.firm()
        case .heavy: Haptics.heavy()
        }
        onLanded()
    }
}

/// The glass card both counter screens share, so bad news and good news
/// read as a pair: a header, then rows that come in one at a time, each
/// number rolling up from zero and landing before the next row comes in.
/// The last row is the big one.
struct OnboardingLedger: View {
    struct Row {
        /// Tracked caps, already localized: "HOURS A DAY".
        let label: String
        let value: Double
        let fractionDigits: Int
        /// Already localized: "3 hours a day".
        let accessibilityText: String
    }

    let header: String
    let rows: [Row]
    let landing: OnboardingRollingNumber.Landing
    /// Flip to true to start the first row.
    let start: Bool
    let onFinished: () -> Void

    @State private var revealed = 0
    @State private var values: [Double]
    @State private var finished = false

    init(header: String, rows: [Row], landing: OnboardingRollingNumber.Landing,
         start: Bool, onFinished: @escaping () -> Void) {
        self.header = header
        self.rows = rows
        self.landing = landing
        self.start = start
        self.onFinished = onFinished
        _values = State(initialValue: Array(repeating: 0, count: rows.count))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            ThemeEyebrow(header)
            ForEach(rows.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    if index > 0 {
                        Rectangle()
                            .fill(Theme.Colors.hairline)
                            .frame(height: 1)
                            .accessibilityHidden(true)
                    }
                    if index == rows.count - 1 {
                        heroRow(index)
                    } else {
                        smallRow(index)
                    }
                }
                // Laid out from the start so nothing reflows as rows come in.
                .opacity(index < revealed ? 1 : 0)
                .offset(y: index < revealed ? 0 : 12)
                .accessibilityHidden(index >= revealed)
            }
        }
        .padding(Theme.Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .premiumGlass(cornerRadius: Theme.Radius.xLarge)
        .task(id: start) {
            guard start, revealed == 0 else { return }
            await reveal(0)
        }
    }

    private func smallRow(_ index: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
            Text(rows[index].label)
                .themeText(.eyebrow)
                .foregroundStyle(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
            Spacer(minLength: Theme.Space.s)
            number(index, font: Theme.Fonts.ui(34, weight: .semibold))
        }
    }

    private func heroRow(_ index: Int) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.xxs) {
            Text(rows[index].label)
                .themeText(.eyebrow)
                .foregroundStyle(Theme.Colors.goldText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
            number(index, font: ThemeTextStyle.counter.font)
                .tracking(ThemeTextStyle.counter.tracking)
                .shadow(color: Theme.Colors.gold.opacity(finished ? 0.5 : 0.15), radius: finished ? 20 : 8)
                .scaleEffect(finished ? 1.06 : 1, anchor: .leading)
        }
    }

    private func number(_ index: Int, font: Font) -> some View {
        OnboardingRollingNumber(value: values[index],
                                fractionDigits: rows[index].fractionDigits,
                                font: font,
                                landing: landing,
                                accessibilityText: rows[index].accessibilityText) {
            landed(index)
        }
        .foregroundStyle(Theme.Gradients.goldText)
    }

    /// Shows row `index`, then rolls its number up from zero.
    @MainActor
    private func reveal(_ index: Int) async {
        guard index < rows.count else { return }
        withAnimation(Theme.Motion.appear) { revealed = index + 1 }
        try? await Task.sleep(nanoseconds: 450_000_000)
        if Task.isCancelled { return }
        let row = rows[index]
        let scale: Double = row.fractionDigits > 0 ? 10 : 1
        if Int((row.value * scale).rounded()) == 0 {
            // Nothing to roll, so no landing would come.
            landed(index)
        } else {
            values[index] = row.value
        }
    }

    @MainActor
    private func landed(_ index: Int) {
        if index >= rows.count - 1 {
            guard !finished else { return }
            withAnimation(Theme.Motion.land) { finished = true }
            onFinished()
        } else {
            Task { @MainActor in
                // A breath on each number before the next row.
                try? await Task.sleep(nanoseconds: 600_000_000)
                await reveal(index + 1)
            }
        }
    }
}

/// When the ledger starts on both counter screens, once the card is in.
private let ledgerStartNanos: UInt64 = 2_000_000_000

// MARK: - Act 3: bad news

/// Their own answers, multiplied out in three steps: hours a day, days a
/// year, then years of life if it keeps going. Each lands heavy.
struct OnboardingBadNewsScreen: View {
    let hours: Int
    let days: Int
    let years: Double
    let yearsFractionDigits: Int
    /// `years`, written for the reader's locale: "5.8".
    let yearsText: String
    let yearsAhead: Int
    /// "It's taking your sleep, your peace, and your joy."
    let costsLine: String
    let onNext: () -> Void

    @State private var visible = false
    @State private var start = false
    @State private var landed = false

    init(hours: Int, days: Int, years: Double, yearsFractionDigits: Int, yearsText: String,
         yearsAhead: Int, costsLine: String, onNext: @escaping () -> Void) {
        self.hours = hours
        self.days = days
        self.years = years
        self.yearsFractionDigits = yearsFractionDigits
        self.yearsText = yearsText
        self.yearsAhead = yearsAhead
        self.costsLine = costsLine
        self.onNext = onNext
    }

    private var rows: [OnboardingLedger.Row] {
        [
            .init(label: String(localized: "HOURS A DAY"), value: Double(hours), fractionDigits: 0,
                  accessibilityText: String(localized: "\(hours) hours a day")),
            .init(label: String(localized: "DAYS A YEAR"), value: Double(days), fractionDigits: 0,
                  accessibilityText: String(localized: "\(days) days a year")),
            .init(label: String(localized: "YEARS OF YOUR LIFE"), value: years, fractionDigits: yearsFractionDigits,
                  accessibilityText: String(localized: "\(yearsText) years of your life")),
        ]
    }

    var body: some View {
        OnboardingPage(cta: String(localized: "Why does this happen?"), ctaVisible: landed, onNext: onNext) {
            ThemeEyebrow(String(localized: "THE BAD NEWS"))
                .themeAppear(visible)
            OnboardingTitle("Fear is taking more than you think.")
                .themeAppear(visible, delay: 0.3)
            Text(costsLine)
                .themeText(.bodyEmphasis)
                .foregroundStyle(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .themeAppear(visible, delay: 0.9)
            OnboardingLedger(header: String(localized: "WHAT FEAR IS TAKING"),
                             rows: rows,
                             landing: .heavy,
                             start: start) {
                landed = true
            }
            .themeAppear(visible, delay: 1.4)
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                Text("That's \(Text(yearsText).foregroundColor(Theme.Colors.goldText)) years of your life handed to fear.")
                    .themeText(.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("What it adds up to if it keeps going, at \(hours) hours a day for the next \(yearsAhead) years.")
                    .themeText(.caption)
                    .foregroundStyle(Theme.Colors.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .opacity(landed ? 1 : 0)
            .accessibilityHidden(!landed)
            .animation(.easeOut(duration: 0.5), value: landed)
        }
        .task {
            visible = true
            try? await Task.sleep(nanoseconds: ledgerStartNanos)
            if Task.isCancelled { return }
            start = true
        }
    }
}

// MARK: - Act 3: why (Romans 12:2)

struct OnboardingWhyScreen: View {
    let onNext: () -> Void
    @State private var visible = false

    init(onNext: @escaping () -> Void) { self.onNext = onNext }

    var body: some View {
        OnboardingPage(cta: String(localized: "How did Jesus answer?"), onNext: onNext) {
            ThemeEyebrow(String(localized: "WHY IT HAPPENS"))
                .themeAppear(visible)
            OnboardingTitle("You can be saved, forgiven, and still stuck.")
                .themeAppear(visible, delay: 0.3)
            Text("Because a mind that isn't renewed \(Text("keeps agreeing with the lie.").foregroundColor(Theme.Colors.goldText))")
                .themeText(.bodyEmphasis)
                .foregroundStyle(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .themeAppear(visible, delay: 1.0)
            OnboardingVerseCard(text: OnboardingScripture.romans12v2, reference: String(localized: "Romans 12:2"))
                .padding(.top, Theme.Space.xs)
                .themeAppear(visible, delay: 1.7)
        }
        .onAppear { visible = true }
    }
}

// MARK: - Act 3: how Jesus answered (Matthew 4:1-11)

struct OnboardingWildernessScreen: View {
    let onNext: () -> Void
    @State private var visible = false

    init(onNext: @escaping () -> Void) { self.onNext = onNext }

    /// One card per temptation and its answer.
    struct Temptation: Identifiable {
        let id: Int
        let thought: String
        let answer: String
        let reference: String
    }

    static let temptations: [Temptation] = [
        Temptation(id: 1, thought: String(localized: "You're hungry. Make these stones bread."),
                   answer: OnboardingScripture.matthew4v4, reference: String(localized: "Matthew 4:4")),
        // TODO(licensing): show the licensed text of Matthew 4:7 here.
        Temptation(id: 2, thought: String(localized: "Throw yourself down. Make God prove He'll catch you."),
                   answer: String(localized: "He refused to put God to the test."),
                   reference: String(localized: "Matthew 4:7")),
        // TODO(licensing): show the licensed text of Matthew 4:10 here.
        Temptation(id: 3, thought: String(localized: "Bow down to me and all of this is yours."),
                   answer: String(localized: "He worshiped God alone, and sent Satan away."),
                   reference: String(localized: "Matthew 4:10")),
    ]

    var body: some View {
        OnboardingPage(cta: String(localized: "Keep going"), onNext: onNext) {
            ThemeEyebrow(String(localized: "MATTHEW 4:1-11"))
                .themeAppear(visible)
            OnboardingTitle("In the wilderness, Satan came with thoughts.")
                .themeAppear(visible, delay: 0.3)
            Text("Jesus didn't argue with them or ignore them. He answered each one: \(Text("\u{201C}It is written.\u{201D}").foregroundColor(Theme.Colors.goldText))")
                .themeText(.bodyEmphasis)
                .foregroundStyle(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .themeAppear(visible, delay: 0.9)
            VStack(spacing: Theme.Space.m) {
                ForEach(Self.temptations) { temptation in
                    card(temptation)
                        .themeAppear(visible, delay: 1.5 + Double(temptation.id - 1) * 0.6)
                }
            }
            .padding(.top, Theme.Space.xs)
        }
        .task {
            visible = true
            // A soft beat as each card lands.
            for index in Self.temptations.indices {
                try? await Task.sleep(nanoseconds: index == 0 ? 1_500_000_000 : 600_000_000)
                if Task.isCancelled { return }
                Haptics.soft()
            }
        }
    }

    private func card(_ temptation: Temptation) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            Text("\u{201C}\(temptation.thought)\u{201D}")
                .themeText(.callout)
                .strikethrough(true, color: Theme.Colors.muted)
                .foregroundStyle(Theme.Colors.muted)
                .fixedSize(horizontal: false, vertical: true)
            Rectangle()
                .fill(Theme.Colors.hairline)
                .frame(height: 1)
                .padding(.vertical, Theme.Space.xxs)
                .accessibilityHidden(true)
            ThemeEyebrow(String(localized: "IT IS WRITTEN"))
            Text(temptation.answer)
                .themeText(.verse)
                .foregroundStyle(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            OnboardingReference(temptation.reference)
                .padding(.top, Theme.Space.xxs)
        }
        .padding(Theme.Space.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .premiumGlass(cornerRadius: Theme.Radius.large)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("The thought: \(temptation.thought). Jesus answered, it is written. \(temptation.answer) \(temptation.reference).")
    }
}

// MARK: - Act 3: Jesus spoke to the storm (Mark 4:39)

struct OnboardingStormScreen: View {
    let onNext: () -> Void
    @State private var visible = false

    init(onNext: @escaping () -> Void) { self.onNext = onNext }

    var body: some View {
        OnboardingPage(cta: String(localized: "So what do I do?"), onNext: onNext) {
            ThemeEyebrow(String(localized: "MARK 4:39"))
                .themeAppear(visible)
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                OnboardingTitle("He didn't worry about the storm.")
                    .themeAppear(visible, delay: 0.3)
                Text("He spoke to it.")
                    .themeText(.title)
                    .foregroundStyle(Theme.Gradients.goldText)
                    .fixedSize(horizontal: false, vertical: true)
                    .themeAppear(visible, delay: 1.0)
            }
            OnboardingVerseCard(text: OnboardingScripture.mark4v39, reference: String(localized: "Mark 4:39"))
                .padding(.top, Theme.Space.xs)
                .themeAppear(visible, delay: 1.7)
        }
        .onAppear { visible = true }
    }
}

// MARK: - Act 3: your turn (2 Corinthians 10:5)

struct OnboardingYourTurnScreen: View {
    let onNext: () -> Void
    @State private var visible = false

    init(onNext: @escaping () -> Void) { self.onNext = onNext }

    private let steps: [(String, String, String)] = [
        ("text.cursor", String(localized: "Name it."), String(localized: "Call the thought what it is.")),
        ("book.fill", String(localized: "Answer it."), String(localized: "Answer it with what God says.")),
        ("mic.fill", String(localized: "Beat it."), String(localized: "Speak the answer out loud.")),
    ]

    var body: some View {
        OnboardingPage(cta: String(localized: "Show me"), onNext: onNext) {
            ThemeEyebrow(String(localized: "YOUR TURN"))
                .themeAppear(visible)
            OnboardingTitle("Take every thought captive.")
                .themeAppear(visible, delay: 0.3)
            OnboardingVerseCard(text: OnboardingScripture.corinthians10v5, reference: String(localized: "2 Corinthians 10:5"))
                .themeAppear(visible, delay: 0.9)
            VStack(alignment: .leading, spacing: Theme.Space.l) {
                ForEach(steps.indices, id: \.self) { index in
                    stepRow(steps[index])
                        .themeAppear(visible, delay: 1.5 + Double(index) * 0.5)
                }
            }
            .padding(.top, Theme.Space.xs)
            Text("Every thought you don't answer, you agree with.")
                .themeText(.headline)
                .foregroundStyle(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Theme.Space.xs)
                .themeAppear(visible, delay: 3.1)
        }
        .task {
            visible = true
            // A soft beat as each step lands.
            for index in steps.indices {
                try? await Task.sleep(nanoseconds: index == 0 ? 1_500_000_000 : 500_000_000)
                if Task.isCancelled { return }
                Haptics.soft()
            }
        }
    }

    private func stepRow(_ step: (String, String, String)) -> some View {
        HStack(alignment: .center, spacing: Theme.Space.m) {
            Image(systemName: step.0)
                .font(Theme.Fonts.ui(16, weight: .semibold))
                .foregroundStyle(Theme.Colors.goldText)
                .frame(width: Theme.Space.xxl, height: Theme.Space.xxl)
                .premiumGlass(in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                Text(step.1)
                    .themeText(.bodyEmphasis)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Text(step.2)
                    .themeText(.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Act 3: good news

/// The pair to the bad-news screen, laid out the same way: the same three
/// numbers, counted up from zero in gold, as time handed back once the
/// thought is taken captive. Each lands firm, not heavy.
struct OnboardingGoodNewsScreen: View {
    let hours: Int
    let days: Int
    let years: Double
    let yearsFractionDigits: Int
    let yearsText: String
    /// "your sleep, your peace, and your joy"
    let costsList: String
    let onNext: () -> Void

    @State private var visible = false
    @State private var start = false
    @State private var landed = false

    init(hours: Int, days: Int, years: Double, yearsFractionDigits: Int, yearsText: String,
         costsList: String, onNext: @escaping () -> Void) {
        self.hours = hours
        self.days = days
        self.years = years
        self.yearsFractionDigits = yearsFractionDigits
        self.yearsText = yearsText
        self.costsList = costsList
        self.onNext = onNext
    }

    private var rows: [OnboardingLedger.Row] {
        [
            .init(label: String(localized: "HOURS A DAY"), value: Double(hours), fractionDigits: 0,
                  accessibilityText: String(localized: "\(hours) hours a day back")),
            .init(label: String(localized: "DAYS A YEAR"), value: Double(days), fractionDigits: 0,
                  accessibilityText: String(localized: "\(days) days a year back")),
            .init(label: String(localized: "YEARS OF YOUR LIFE"), value: years, fractionDigits: yearsFractionDigits,
                  accessibilityText: String(localized: "\(yearsText) years of your life back")),
        ]
    }

    var body: some View {
        OnboardingPage(cta: String(localized: "What if the storm comes?"), ctaVisible: landed, onNext: onNext) {
            ThemeEyebrow(String(localized: "THE GOOD NEWS"))
                .themeAppear(visible)
            OnboardingTitle("Answering a thought takes under a minute.")
                .themeAppear(visible, delay: 0.3)
            Text("Fear never had a right to \(costsList).")
                .themeText(.bodyEmphasis)
                .foregroundStyle(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .themeAppear(visible, delay: 0.9)
            OnboardingLedger(header: String(localized: "WHAT YOU TAKE BACK"),
                             rows: rows,
                             landing: .firm,
                             start: start) {
                landed = true
            }
            .themeAppear(visible, delay: 1.4)
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                Text("Take it captive, and you take those years back.")
                    .themeText(.headline)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Time the thought was taking, handed back to you to live in peace.")
                    .themeText(.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .opacity(landed ? 1 : 0)
            .accessibilityHidden(!landed)
            .animation(.easeOut(duration: 0.5), value: landed)
        }
        .task {
            visible = true
            try? await Task.sleep(nanoseconds: ledgerStartNanos)
            if Task.isCancelled { return }
            start = true
        }
    }
}

// MARK: - Act 3: the promise (Joshua 21:45, Isaiah 26:3)

/// The verses of the promise screen, from the bundled public-domain Bibles
/// (Resources/Bible): the Berean Standard Bible in English, the Reina-Valera
/// 1909 in Spanish, in the app's current language. The texts are copied
/// exactly from bible_bsb.json and bible_rv1909.json.
///
/// TODO(bible): read "JOS 21:45" and "ISA 26:3" through BibleService once it
/// lands, and delete the copies below.
enum OnboardingPromiseVerses {
    struct Verse {
        let text: String
        /// Reference and translation, in the verse's own language.
        let citation: String
    }

    /// The language the app is showing (its preferred localization, which
    /// follows the per-app language setting), so verse and UI always match.
    static var isSpanish: Bool {
        let language = Bundle.main.preferredLocalizations.first ?? Locale.current.identifier
        return language.lowercased().hasPrefix("es")
    }

    static var joshua21v45: Verse {
        isSpanish
            ? Verse(text: "No faltó palabra de todas la buenas que habló Jehová á la casa de Israel; todo se cumplió.",
                    citation: "Josué 21:45 \u{00B7} RV1909")
            : Verse(text: "Not one of all the LORD’s good promises to the house of Israel had failed; everything was fulfilled.",
                    citation: "Joshua 21:45 \u{00B7} BSB")
    }

    static var isaiah26v3: Verse {
        isSpanish
            ? Verse(text: "Tú le guardarás en completa paz, cuyo pensamiento en ti persevera; porque en ti se ha confiado.",
                    citation: "Isaías 26:3 \u{00B7} RV1909")
            : Verse(text: "You will keep in perfect peace the steadfast of mind, because he trusts in You.",
                    citation: "Isaiah 26:3 \u{00B7} BSB")
    }
}

/// Right after the good news: the storm may still come, but how it ends is
/// already written. Not one of His promises has failed.
struct OnboardingPromiseScreen: View {
    let onNext: () -> Void
    @State private var visible = false

    init(onNext: @escaping () -> Void) { self.onNext = onNext }

    private let verses = [OnboardingPromiseVerses.joshua21v45, OnboardingPromiseVerses.isaiah26v3]

    var body: some View {
        OnboardingPage(cta: String(localized: "Let's answer one"), onNext: onNext) {
            ThemeEyebrow(String(localized: "HIS PROMISES"))
                .themeAppear(visible)
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                OnboardingTitle("The storm may still come.")
                    .themeAppear(visible, delay: 0.3)
                Text("The outcome is already settled.")
                    .themeText(.title)
                    .foregroundStyle(Theme.Gradients.goldText)
                    .fixedSize(horizontal: false, vertical: true)
                    .themeAppear(visible, delay: 1.0)
            }
            Text("Fear tells you how it will end. God already told you.")
                .themeText(.bodyEmphasis)
                .foregroundStyle(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .themeAppear(visible, delay: 1.6)
            VStack(spacing: Theme.Space.m) {
                ForEach(verses.indices, id: \.self) { index in
                    OnboardingVerseCard(text: verses[index].text, reference: verses[index].citation)
                        .themeAppear(visible, delay: 2.2 + Double(index) * 0.6)
                }
            }
            .padding(.top, Theme.Space.xs)
            Text("Not one has failed. Not one will fail you.")
                .themeText(.headline)
                .foregroundStyle(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Theme.Space.xs)
                .themeAppear(visible, delay: 3.6)
        }
        .task {
            visible = true
            // A soft beat as each verse lands.
            for index in verses.indices {
                try? await Task.sleep(nanoseconds: index == 0 ? 2_200_000_000 : 600_000_000)
                if Task.isCancelled { return }
                Haptics.soft()
            }
        }
    }
}

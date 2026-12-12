//
//  OnboardingStoryScreens.swift
//  TakeItCaptive
//
//  Acts 1 and 3: the opening beats and the name, then the teaching screens
//  (bad news, Romans 12:2, Matthew 4:1-11, Mark 4:39, 2 Corinthians 10:5,
//  good news). Lifted from the inheritance arm's intro, name, counter and
//  why screens.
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
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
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
                    TypewriterText("I'll help you answer the thoughts that keep coming back.", delay: 0.3)
                        .themeText(.bodyEmphasis)
                        .foregroundColor(Theme.Colors.textSecondary)
                    TypewriterText("First, what's your name?", delay: 1.6)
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

            GoldButton(title: "Continue", action: onContinue)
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

// MARK: - Act 3: the counter pair

/// The glass card both counter screens share, so bad news and good news
/// read as a pair: a lead-in line, the big gold number with its unit on the
/// same baseline, and the line that finishes the sentence.
struct OnboardingCounterCard: View {
    let leadIn: String
    let value: Int
    /// The final number, for "day" or "days".
    let days: Int
    let tail: String
    let accessibilityUnit: String
    let landed: Bool
    let visible: Bool
    let delay: Double
    let onLanded: () -> Void

    init(leadIn: String, value: Int, days: Int, tail: String, accessibilityUnit: String,
         landed: Bool, visible: Bool, delay: Double, onLanded: @escaping () -> Void) {
        self.leadIn = leadIn
        self.value = value
        self.days = days
        self.tail = tail
        self.accessibilityUnit = accessibilityUnit
        self.landed = landed
        self.visible = visible
        self.delay = delay
        self.onLanded = onLanded
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(leadIn)
                .themeText(.headline)
                .foregroundStyle(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.s) {
                RollingCounter(value: value, font: ThemeTextStyle.counter.font,
                               accessibilityUnit: accessibilityUnit, onLanded: onLanded)
                    .tracking(ThemeTextStyle.counter.tracking)
                    .foregroundStyle(Theme.Gradients.goldText)
                    .shadow(color: Theme.Colors.gold.opacity(landed ? 0.5 : 0.15), radius: landed ? 20 : 8)
                    .scaleEffect(landed ? 1.06 : 1, anchor: .leading)
                Text(days == 1 ? "day a year" : "days a year")
                    .themeText(.headline)
                    .foregroundStyle(Theme.Gradients.goldText)
                    .accessibilityHidden(true)
                Spacer(minLength: 0)
            }
            Text(tail)
                .themeText(.headline)
                .foregroundStyle(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .themeAppear(visible, delay: delay + 0.4)
        }
        .padding(Theme.Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .premiumGlass(cornerRadius: Theme.Radius.xLarge)
        .themeAppear(visible, delay: delay)
    }
}

/// When the counter starts rolling on both counter screens, once the card is in.
private let counterStartNanos: UInt64 = 1_300_000_000

// MARK: - Act 3: bad news

struct OnboardingBadNewsScreen: View {
    let replayPhrase: String
    let days: Int
    let onNext: () -> Void

    @State private var visible = false
    @State private var value = 0
    @State private var landed = false

    init(replayPhrase: String, days: Int, onNext: @escaping () -> Void) {
        self.replayPhrase = replayPhrase
        self.days = days
        self.onNext = onNext
    }

    var body: some View {
        OnboardingPage(cta: "Why does this happen?", ctaVisible: landed, onNext: onNext) {
            ThemeEyebrow("THE BAD NEWS")
                .themeAppear(visible)
            Text("Your mind replays it about \(Text(replayPhrase).foregroundColor(Theme.Colors.goldText)) a day.")
                .themeText(.title)
                .foregroundStyle(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .themeAppear(visible, delay: 0.3)
            OnboardingCounterCard(leadIn: "That's about",
                                  value: value,
                                  days: days,
                                  tail: "in agreement with the thought.",
                                  accessibilityUnit: "days a year",
                                  landed: landed,
                                  visible: visible,
                                  delay: 0.8) {
                withAnimation(Theme.Motion.land) { landed = true }
            }
            Text("Your answer, every day for a year, counted in full 24-hour days.")
                .themeText(.caption)
                .foregroundStyle(Theme.Colors.muted)
                .fixedSize(horizontal: false, vertical: true)
                .opacity(landed ? 1 : 0)
                .animation(.easeOut(duration: 0.5), value: landed)
        }
        .task {
            visible = true
            try? await Task.sleep(nanoseconds: counterStartNanos)
            if Task.isCancelled { return }
            value = days
            if days == 0 { landed = true }
        }
    }
}

// MARK: - Act 3: why (Romans 12:2)

struct OnboardingWhyScreen: View {
    let onNext: () -> Void
    @State private var visible = false

    init(onNext: @escaping () -> Void) { self.onNext = onNext }

    var body: some View {
        OnboardingPage(cta: "How did Jesus answer?", onNext: onNext) {
            ThemeEyebrow("WHY IT HAPPENS")
                .themeAppear(visible)
            OnboardingTitle("You can be saved, forgiven, and still stuck.")
                .themeAppear(visible, delay: 0.3)
            Text("Because a mind that isn't renewed \(Text("keeps agreeing with the lie.").foregroundColor(Theme.Colors.goldText))")
                .themeText(.bodyEmphasis)
                .foregroundStyle(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .themeAppear(visible, delay: 1.0)
            OnboardingVerseCard(text: OnboardingScripture.romans12v2, reference: "Romans 12:2")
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
        Temptation(id: 1, thought: "You're hungry. Make these stones bread.",
                   answer: OnboardingScripture.matthew4v4, reference: "Matthew 4:4"),
        // TODO(licensing): show the licensed text of Matthew 4:7 here.
        Temptation(id: 2, thought: "Throw yourself down. Make God prove He'll catch you.",
                   answer: "He refused to put God to the test.", reference: "Matthew 4:7"),
        // TODO(licensing): show the licensed text of Matthew 4:10 here.
        Temptation(id: 3, thought: "Bow down to me and all of this is yours.",
                   answer: "He worshiped God alone, and sent Satan away.", reference: "Matthew 4:10"),
    ]

    var body: some View {
        OnboardingPage(cta: "Keep going", onNext: onNext) {
            ThemeEyebrow("MATTHEW 4:1-11")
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
            ThemeEyebrow("IT IS WRITTEN")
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
        OnboardingPage(cta: "So what do I do?", onNext: onNext) {
            ThemeEyebrow("MARK 4:39")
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
            OnboardingVerseCard(text: OnboardingScripture.mark4v39, reference: "Mark 4:39")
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
        ("text.cursor", "Name it.", "Call the thought what it is."),
        ("book.fill", "Answer it.", "Answer it with what God says."),
        ("mic.fill", "Beat it.", "Speak the answer out loud."),
    ]

    var body: some View {
        OnboardingPage(cta: "Show me", onNext: onNext) {
            ThemeEyebrow("YOUR TURN")
                .themeAppear(visible)
            OnboardingTitle("Take every thought captive.")
                .themeAppear(visible, delay: 0.3)
            OnboardingVerseCard(text: OnboardingScripture.corinthians10v5, reference: "2 Corinthians 10:5")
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

/// The pair to the bad-news screen, laid out the same way: the same number,
/// counted up from zero, as time given back to live in peace once the
/// thought is taken captive.
struct OnboardingGoodNewsScreen: View {
    let days: Int
    let onNext: () -> Void

    @State private var visible = false
    @State private var value = 0
    @State private var landed = false

    init(days: Int, onNext: @escaping () -> Void) {
        self.days = days
        self.onNext = onNext
    }

    var body: some View {
        OnboardingPage(cta: "Let's answer one", ctaVisible: landed, onNext: onNext) {
            ThemeEyebrow("THE GOOD NEWS")
                .themeAppear(visible)
            OnboardingTitle("Answering a thought takes under a minute.")
                .themeAppear(visible, delay: 0.3)
            OnboardingCounterCard(leadIn: "Take it captive, and you get back",
                                  value: value,
                                  days: days,
                                  tail: "to live in peace.",
                                  accessibilityUnit: "days a year in peace",
                                  landed: landed,
                                  visible: visible,
                                  delay: 0.8) {
                withAnimation(Theme.Motion.land) { landed = true }
            }
            Text("Time the thought was taking, handed back to you.")
                .themeText(.body)
                .foregroundStyle(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .opacity(landed ? 1 : 0)
                .animation(.easeOut(duration: 0.5), value: landed)
        }
        .task {
            visible = true
            // Count up from zero once the card is on screen, the same way the
            // bad-news number does.
            try? await Task.sleep(nanoseconds: counterStartNanos)
            if Task.isCancelled { return }
            value = days
            if days == 0 { landed = true }
        }
    }
}

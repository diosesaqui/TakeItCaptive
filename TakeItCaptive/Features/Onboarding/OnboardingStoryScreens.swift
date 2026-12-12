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
                VStack(alignment: .leading, spacing: 22) {
                    content()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 28)
                .padding(.top, 96)
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            GoldButton(title: cta, action: onNext)
                .padding(.horizontal, 24)
                .padding(.bottom, 30)
                .opacity(ctaVisible ? 1 : 0)
                .disabled(!ctaVisible)
                .animation(.easeOut(duration: 0.4), value: ctaVisible)
        }
    }
}

/// A verse in serif type on a soft gold card, reference beneath in gold caps.
struct OnboardingVerseCard: View {
    let text: String
    let reference: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\u{201C}\(text)\u{201D}")
                .font(Theme.Fonts.verse(20))
                .foregroundColor(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(reference.uppercased())
                .font(Theme.Fonts.ui(12, weight: .semibold))
                .kerning(1.2)
                .foregroundColor(Theme.Colors.goldText)
        }
        .padding(.vertical, 18)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.Colors.gold.opacity(0.07)))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
            .strokeBorder(Theme.Colors.gold.opacity(0.28), lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(text). \(reference)")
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

    @State private var locked = false
    @State private var breathe = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(beat: Int, lines: [String], onTap: @escaping () -> Void) {
        self.beat = beat
        self.lines = lines
        self.onTap = onTap
    }

    private var isLastBeat: Bool { beat >= lines.count - 1 }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ZStack {
                    TypewriterText(lines[min(beat, lines.count - 1)], charactersPerSecond: 28, delay: 0.25)
                        .font(Theme.Fonts.ui(22, weight: .semibold))
                        .foregroundColor(Theme.Colors.textPrimary)
                        .multilineTextAlignment(.center)
                        .shadow(color: .black.opacity(0.6), radius: 8)
                        .id(beat)
                        .transition(.opacity)
                        .accessibilityAddTraits(.isHeader)
                }
                .padding(.horizontal, 32)
                .position(x: geo.size.width / 2, y: geo.size.height * 0.24)

                CaptiveLinkMark(locked: locked)
                    .frame(width: 180, height: 180)
                    .position(x: geo.size.width / 2, y: geo.size.height * 0.52)

                Button(action: onTap) {
                    Text("TAP TO CONTINUE")
                        .font(Theme.Fonts.ui(15, weight: .semibold))
                        .kerning(0.8)
                        .foregroundColor(Theme.Colors.goldText)
                        .opacity(breathe ? 1 : 0.55)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 48)
                        .background(Capsule().fill(Color.white.opacity(0.05)))
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
                }
                .buttonStyle(GoldPressStyle())
                .accessibilityLabel("Continue")
                .padding(.horizontal, 24)
                .position(x: geo.size.width / 2, y: geo.size.height - 58)
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
        }
        .animation(.easeInOut(duration: 0.5), value: beat)
        .onAppear {
            if isLastBeat { locked = true }
            guard !reduceMotion else { breathe = true; return }
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) { breathe = true }
        }
        // On the last line the bubble swings through the link and locks it.
        .onChange(of: beat) { _, newBeat in
            guard newBeat >= lines.count - 1, !locked else { return }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 450_000_000)
                locked = true
                try? await Task.sleep(nanoseconds: 250_000_000)
                Haptics.heavy()
            }
        }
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
        VStack(alignment: .leading, spacing: 18) {
            ChatHeaderMark()
            TypewriterText("I'll help you answer the thoughts that keep coming back.", delay: 0.3)
                .font(Theme.Fonts.ui(16, weight: .medium))
                .foregroundColor(Theme.Colors.textSecondary)
            TypewriterText("First, what's your name?", delay: 1.6)
                .font(Theme.Fonts.ui(20, weight: .semibold))
                .foregroundColor(Theme.Colors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            TextField("", text: $name, prompt: Text("Name").foregroundColor(Theme.Colors.muted))
                .font(Theme.Fonts.ui(17, weight: .medium))
                .foregroundColor(Theme.Colors.textPrimary)
                .tint(Theme.Colors.gold)
                .textContentType(.givenName)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.continue)
                .focused($focused)
                .onSubmit(onContinue)
                .padding(.horizontal, 20)
                .frame(minHeight: 52)
                .background(Capsule().fill(Theme.Colors.nightRaised))
                .overlay(Capsule().strokeBorder(focused ? Theme.Colors.gold.opacity(0.6) : Theme.Colors.hairline,
                                                lineWidth: 1))
                .shadow(color: Theme.Colors.gold.opacity(focused ? 0.18 : 0), radius: 12)
                .animation(.easeOut(duration: 0.25), value: focused)
                .onChange(of: name) { _, _ in Haptics.tick() }
                .accessibilityLabel("Your first name")
                .themeAppear(visible, delay: 2.2)
            GoldButton(title: "Continue", action: onContinue)
                .themeAppear(visible, delay: 2.5)
            Spacer()
        }
        .padding(.horizontal, 24)
        .task {
            visible = true
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            focused = true
        }
    }
}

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
            (Text("Your mind replays it about ")
                + Text(replayPhrase).foregroundColor(Theme.Colors.goldText)
                + Text(" a day."))
                .font(Theme.Fonts.ui(22, weight: .semibold))
                .foregroundColor(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .themeAppear(visible)
            Text("That's about")
                .font(Theme.Fonts.ui(17, weight: .semibold))
                .foregroundColor(Theme.Colors.textPrimary)
                .themeAppear(visible, delay: 0.5)
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                RollingCounter(value: value, font: Theme.Fonts.ui(64, weight: .bold),
                               accessibilityUnit: "days a year") {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.5)) { landed = true }
                }
                .foregroundStyle(Theme.Gradients.goldText)
                .shadow(color: Theme.Colors.gold.opacity(landed ? 0.55 : 0.2), radius: landed ? 22 : 8)
                .scaleEffect(landed ? 1.06 : 1, anchor: .leading)
                Text(days == 1 ? "day a year" : "days a year")
                    .font(Theme.Fonts.ui(22, weight: .bold))
                    .foregroundStyle(Theme.Gradients.goldText)
                    .accessibilityHidden(true)
            }
            .themeAppear(visible, delay: 0.5)
            Text("in agreement with the thought.")
                .font(Theme.Fonts.ui(17, weight: .semibold))
                .foregroundColor(Theme.Colors.textPrimary)
                .themeAppear(visible, delay: 1.2)
            Text("Your answer, every day for a year, counted in full 24-hour days.")
                .font(Theme.Fonts.ui(12))
                .foregroundColor(Theme.Colors.muted)
                .themeAppear(visible, delay: 1.8)
        }
        .task {
            visible = true
            try? await Task.sleep(nanoseconds: 900_000_000)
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
            Text("You can be saved, forgiven, and still stuck.")
                .font(Theme.Fonts.ui(26, weight: .bold))
                .foregroundColor(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .themeAppear(visible, delay: 0.3)
            (Text("Because a mind that isn't renewed ")
                + Text("keeps agreeing with the lie.").foregroundColor(Theme.Colors.goldText).bold())
                .font(Theme.Fonts.ui(17, weight: .medium))
                .foregroundColor(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .themeAppear(visible, delay: 1.0)
            OnboardingVerseCard(text: OnboardingScripture.romans12v2, reference: "Romans 12:2")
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
            Text("In the wilderness, Satan came with thoughts.")
                .font(Theme.Fonts.ui(24, weight: .bold))
                .foregroundColor(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .themeAppear(visible, delay: 0.3)
            (Text("Jesus didn't argue with them or ignore them. He answered each one: ")
                + Text("\u{201C}It is written.\u{201D}").foregroundColor(Theme.Colors.goldText).bold())
                .font(Theme.Fonts.ui(17, weight: .medium))
                .foregroundColor(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .themeAppear(visible, delay: 0.9)
            ForEach(Self.temptations) { temptation in
                card(temptation)
                    .themeAppear(visible, delay: 1.5 + Double(temptation.id - 1) * 0.6)
            }
        }
        .onAppear {
            visible = true
            Task { @MainActor in
                for index in Self.temptations.indices {
                    try? await Task.sleep(nanoseconds: index == 0 ? 1_500_000_000 : 600_000_000)
                    Haptics.soft()
                }
            }
        }
    }

    private func card(_ temptation: Temptation) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\u{201C}\(temptation.thought)\u{201D}")
                .font(Theme.Fonts.ui(14, weight: .medium))
                .strikethrough(true, color: Theme.Colors.muted)
                .foregroundColor(Theme.Colors.muted)
                .fixedSize(horizontal: false, vertical: true)
            ThemeEyebrow("IT IS WRITTEN")
            Text(temptation.answer)
                .font(Theme.Fonts.verse(18))
                .foregroundColor(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(temptation.reference)
                .font(Theme.Fonts.ui(12, weight: .semibold))
                .foregroundColor(Theme.Colors.goldText)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .themeCard(cornerRadius: 22)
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
            Text("He didn't worry about the storm.")
                .font(Theme.Fonts.ui(26, weight: .bold))
                .foregroundColor(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .themeAppear(visible, delay: 0.3)
            Text("He spoke to it.")
                .font(Theme.Fonts.ui(26, weight: .bold))
                .foregroundStyle(Theme.Gradients.goldText)
                .themeAppear(visible, delay: 1.0)
            OnboardingVerseCard(text: OnboardingScripture.mark4v39, reference: "Mark 4:39")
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
            Text("Take every thought captive.")
                .font(Theme.Fonts.ui(26, weight: .bold))
                .foregroundColor(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .themeAppear(visible, delay: 0.3)
            OnboardingVerseCard(text: OnboardingScripture.corinthians10v5, reference: "2 Corinthians 10:5")
                .themeAppear(visible, delay: 0.9)
            ForEach(steps.indices, id: \.self) { index in
                HStack(alignment: .top, spacing: 16) {
                    Image(systemName: steps[index].0)
                        .font(Theme.Fonts.ui(15, weight: .semibold))
                        .foregroundColor(Theme.Colors.goldText)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Theme.Colors.gold.opacity(0.14)))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(steps[index].1)
                            .font(Theme.Fonts.ui(17, weight: .semibold))
                            .foregroundColor(Theme.Colors.textPrimary)
                        Text(steps[index].2)
                            .font(Theme.Fonts.ui(15))
                            .foregroundColor(Theme.Colors.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
                .themeAppear(visible, delay: 1.5 + Double(index) * 0.5)
            }
            Text("Every thought you don't answer, you agree with.")
                .font(Theme.Fonts.ui(17, weight: .semibold))
                .foregroundColor(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
                .themeAppear(visible, delay: 3.1)
        }
        .onAppear {
            visible = true
            Task { @MainActor in
                for index in steps.indices {
                    try? await Task.sleep(nanoseconds: index == 0 ? 1_500_000_000 : 500_000_000)
                    Haptics.soft()
                }
            }
        }
    }
}

// MARK: - Act 3: good news

/// The pair to the bad-news screen: the same number, counted up again, but as
/// time given back to live in peace once the thought is taken captive.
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
            Text("Answering a thought takes under a minute.")
                .font(Theme.Fonts.ui(24, weight: .bold))
                .foregroundColor(Theme.Colors.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .themeAppear(visible, delay: 0.3)
            Text("Take it captive, and you get back")
                .font(Theme.Fonts.ui(17, weight: .semibold))
                .foregroundColor(Theme.Colors.textPrimary)
                .themeAppear(visible, delay: 0.8)
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                RollingCounter(value: value, font: Theme.Fonts.ui(64, weight: .bold),
                               accessibilityUnit: "days a year in peace") {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.5)) { landed = true }
                }
                .foregroundStyle(Theme.Gradients.goldText)
                .shadow(color: Theme.Colors.gold.opacity(landed ? 0.55 : 0.2), radius: landed ? 22 : 8)
                .scaleEffect(landed ? 1.06 : 1, anchor: .leading)
                Text(days == 1 ? "day a year" : "days a year")
                    .font(Theme.Fonts.ui(22, weight: .bold))
                    .foregroundStyle(Theme.Gradients.goldText)
                    .accessibilityHidden(true)
            }
            .themeAppear(visible, delay: 0.8)
            Text("to live in peace.")
                .font(Theme.Fonts.ui(17, weight: .semibold))
                .foregroundColor(Theme.Colors.textPrimary)
                .themeAppear(visible, delay: 1.2)
            Text("Time the thought was taking, handed back to you.")
                .font(Theme.Fonts.ui(15, weight: .medium))
                .foregroundColor(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .opacity(landed ? 1 : 0)
                .animation(.easeOut(duration: 0.5), value: landed)
        }
        .task {
            visible = true
            // Count up from zero once the number is on screen, the same way
            // the bad-news number does.
            try? await Task.sleep(nanoseconds: 1_300_000_000)
            value = days
            if days == 0 { landed = true }
        }
    }
}

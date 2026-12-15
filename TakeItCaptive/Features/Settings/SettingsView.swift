import SwiftUI
import UIKit
import CaptiveCore

/// Settings (spec, "MVP scope and screens"): SpeakLife row on top, then How
/// Jesus answered, reminders, language, purchases, crisis resources, and
/// the Rate row, legal links, care disclaimer and version at the bottom.
///
/// Pushed as `AppRouter.Route.settings` inside Home's NavigationStack, so it
/// does not make its own stack. Reads `AppEnvironment` and `AppRouter` from
/// the environment.
struct SettingsView: View {
    @EnvironmentObject private var env: AppEnvironment

    var body: some View {
        SettingsScreen(environment: env)
    }
}

@MainActor
private struct SettingsScreen: View {
    @StateObject private var model: SettingsViewModel
    @EnvironmentObject private var router: AppRouter
    @Environment(\.openURL) private var openURL
    @State private var showCrisis = false

    init(environment: AppEnvironment) {
        _model = StateObject(wrappedValue: SettingsViewModel(environment: environment))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.xl) {
                bridgeSection
                methodSection
                remindersSection
                languageSection
                purchasesSection
                crisisSection
                aboutSection
            }
            .padding(.horizontal, Theme.Space.screen)
            .padding(.top, Theme.Space.m)
            .padding(.bottom, Theme.Space.xxl)
        }
        .tint(Theme.Colors.gold)
        .premiumBackground(glow: 0.4)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Settings")
                    .themeText(.button)
                    .foregroundColor(Theme.Colors.textPrimary)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .preferredColorScheme(.dark)
        .onAppear { model.refresh() }
        // The paywall is a full-screen cover; when it closes, the user may
        // have subscribed, so hide the Premium row and refresh.
        .onChange(of: router.cover) { _, newCover in
            if newCover == nil { model.refresh() }
        }
        // Notifications were refused: the switch springs back off.
        .onChange(of: model.showNotificationsDenied) { _, denied in
            if denied { Haptics.warning() }
        }
        .sheet(isPresented: $showCrisis) {
            CrisisView(closeTitle: CrisisScreenText.close) { showCrisis = false }
                .environmentObject(router)
        }
        .alert(restoreAlertTitle,
               isPresented: restoreAlertBinding,
               presenting: model.restoreOutcome) { _ in
            Button("OK", role: .cancel) { model.restoreOutcome = nil }
        } message: { outcome in
            Text(outcome == .restored
                 ? String(localized: "Take It Captive Premium is active on this device.")
                 : String(localized: "We couldn't find a Take It Captive Premium purchase for this Apple ID."))
        }
        .alert("Notifications are off", isPresented: $model.showNotificationsDenied) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url)
                }
            }
            Button("Not now", role: .cancel) {}
        } message: {
            Text("To get your verse back through the day, allow notifications for Take It Captive in the Settings app.")
        }
    }

    // MARK: - Sections

    /// The featured card at the top.
    private var bridgeSection: some View {
        SpeakLifeBridgeCard(placement: .settings)
    }

    private var methodSection: some View {
        SettingsSection(String(localized: "The method")) {
            Button {
                router.push(.howJesusAnswered)
            } label: {
                SettingsRow(title: String(localized: "How Jesus answered"),
                            subtitle: String(localized: "Every thought, answered with the Word"),
                            systemImage: "book.closed",
                            accessory: .chevron)
            }
            .buttonStyle(SettingsRowPressStyle())
            .accessibilityLabel("How Jesus answered")
            .accessibilityHint("Shows how Jesus answered every thought with the Word.")
        }
    }

    private var remindersSection: some View {
        SettingsSection(String(localized: "Reminders"),
                        footer: model.remindersEnabled && model.checkInsEnabled
                            ? String(localized: "A morning and an evening check-in. Turn them off to get speak it again reminders through the day instead.")
                            : String(localized: "The more you speak it, the more you beat it. Mark a thought Overcome to stop its reminders.")) {
            Toggle(isOn: Binding(
                get: { model.remindersEnabled },
                set: { newValue in
                    Haptics.selection()
                    model.setRemindersEnabled(newValue)
                }
            )) {
                SettingsRow(title: String(localized: "Notifications"),
                            systemImage: "bell",
                            accessory: .hidden,
                            insets: false)
            }
            .toggleStyle(.switch)
            .tint(Theme.Colors.gold)
            .padding(.horizontal, Theme.Space.m)
            .frame(minHeight: Theme.Space.control)
            .accessibilityHint("Lets Take It Captive send your check-ins and reminders.")

            if model.remindersEnabled {
                SettingsDivider()
                checkInsRow
                if !model.checkInsEnabled {
                    SettingsDivider()
                    hardestHourRow
                    SettingsDivider()
                    remindersPerDayRow
                }
            }
        }
        .animation(Theme.Motion.select, value: model.remindersEnabled)
        .animation(Theme.Motion.select, value: model.checkInsEnabled)
    }

    private var checkInsRow: some View {
        Toggle(isOn: Binding(
            get: { model.checkInsEnabled },
            set: { newValue in
                Haptics.selection()
                model.setCheckInsEnabled(newValue)
            }
        )) {
            SettingsRow(title: String(localized: "Morning and evening check-ins"),
                        systemImage: "sun.horizon",
                        accessory: .hidden,
                        insets: false)
        }
        .toggleStyle(.switch)
        .tint(Theme.Colors.gold)
        .padding(.horizontal, Theme.Space.m)
        .frame(minHeight: Theme.Space.control)
        .accessibilityHint("Off sends speak it again reminders through the day instead.")
    }

    private var hardestHourRow: some View {
        HStack(spacing: Theme.Space.s) {
            SettingsRow(title: String(localized: "When it hits hardest"),
                        systemImage: "clock",
                        accessory: .hidden,
                        insets: false)
                .accessibilityHidden(true)
            Menu {
                Picker("When it hits hardest", selection: Binding(
                    get: { model.hardestHour },
                    set: { newValue in
                        if newValue != model.hardestHour { Haptics.selection() }
                        model.setHardestHour(newValue)
                    }
                )) {
                    ForEach(0..<24, id: \.self) { hour in
                        Text(SettingsViewModel.hourLabel(hour)).tag(hour)
                    }
                }
            } label: {
                SettingsValueChip(text: SettingsViewModel.hourLabel(model.hardestHour))
            }
            .accessibilityLabel("When it hits hardest")
            .accessibilityValue(SettingsViewModel.hourLabel(model.hardestHour))
            .accessibilityHint("Reminders lean toward this time of day.")
        }
        .padding(.horizontal, Theme.Space.m)
        .frame(minHeight: Theme.Space.control)
    }

    private var remindersPerDayRow: some View {
        let range = UserSettings.remindersPerDayRange
        return HStack(spacing: Theme.Space.s) {
            SettingsRow(title: String(localized: "\(model.remindersPerDay) times a day"),
                        systemImage: "repeat",
                        accessory: .hidden,
                        insets: false)
            SettingsStepper(canDecrement: model.remindersPerDay > range.lowerBound,
                            canIncrement: model.remindersPerDay < range.upperBound,
                            onDecrement: { changeRemindersPerDay(by: -1) },
                            onIncrement: { changeRemindersPerDay(by: 1) })
        }
        .padding(.horizontal, Theme.Space.m)
        .frame(minHeight: Theme.Space.control)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Reminders per day")
        .accessibilityValue("\(model.remindersPerDay) times a day")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: changeRemindersPerDay(by: 1)
            case .decrement: changeRemindersPerDay(by: -1)
            @unknown default: break
            }
        }
    }

    private func changeRemindersPerDay(by step: Int) {
        let range = UserSettings.remindersPerDayRange
        let next = model.remindersPerDay + step
        guard range.contains(next) else { return }
        Haptics.selection()
        model.setRemindersPerDay(next)
    }

    /// Spec ("Localization"): the app follows the phone's language; this row
    /// opens the iOS settings page where a per-app language can be chosen.
    /// Verses come from the bundled public-domain Bible for that language.
    private var languageSection: some View {
        SettingsSection(String(localized: "Language"),
                        footer: String(localized: "Verses are from the Berean Standard Bible in English and the Reina-Valera 1909 in Spanish.")) {
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url)
                }
            } label: {
                SettingsRow(title: String(localized: "Language"),
                            subtitle: currentLanguageName,
                            systemImage: "globe",
                            accessory: .external)
            }
            .buttonStyle(SettingsRowPressStyle())
            .accessibilityLabel(Text("Language"))
            .accessibilityValue(Text(currentLanguageName))
            .accessibilityHint(Text("Opens iOS Settings, where you can choose the app's language."))
        }
    }

    /// "English" or "Español", in that language.
    private var currentLanguageName: String {
        let code = AppLanguage.current().rawValue
        let name = Locale(identifier: code).localizedString(forLanguageCode: code) ?? code
        return name.prefix(1).uppercased() + name.dropFirst()
    }

    private var purchasesSection: some View {
        SettingsSection(String(localized: "Premium")) {
            if !model.isSubscribed {
                Button {
                    router.showPaywall(.settings)
                } label: {
                    SettingsRow(title: String(localized: "Get Take It Captive Premium"),
                                systemImage: "crown.fill",
                                titleColor: Theme.Colors.goldText,
                                accessory: .chevron)
                }
                .buttonStyle(SettingsRowPressStyle())
                .accessibilityLabel("Get Take It Captive Premium")
                .accessibilityHint("Shows the subscription options.")

                SettingsDivider()
            }

            Button {
                model.restorePurchases()
            } label: {
                SettingsRow(title: String(localized: "Restore purchases"),
                            systemImage: "arrow.clockwise",
                            accessory: model.isRestoring ? .progress : .hidden)
            }
            .buttonStyle(SettingsRowPressStyle())
            .disabled(model.isRestoring)
            .accessibilityLabel(model.isRestoring ? String(localized: "Restoring purchases") : String(localized: "Restore purchases"))
        }
    }

    /// Kept clearly visible: its own card, with a line that says what it is.
    private var crisisSection: some View {
        SettingsSection(String(localized: "Support")) {
            Button {
                showCrisis = true
            } label: {
                SettingsRow(title: String(localized: "Crisis resources"),
                            subtitle: String(localized: "Talk to someone right now"),
                            systemImage: "heart.fill",
                            accessory: .chevron)
            }
            .buttonStyle(SettingsRowPressStyle())
            .accessibilityLabel("Crisis resources")
            .accessibilityHint("Shows ways to talk to someone right now.")
        }
    }

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            if model.reviewURL != nil || !SettingsLinks.legal.isEmpty {
                SettingsSection(String(localized: "About")) {
                    if let reviewURL = model.reviewURL {
                        rateRow(reviewURL)
                    }
                    ForEach(Array(SettingsLinks.legal.enumerated()), id: \.element.title) { index, link in
                        if index > 0 || model.reviewURL != nil {
                            SettingsDivider()
                        }
                        Link(destination: link.url) {
                            SettingsRow(title: link.title,
                                        systemImage: link.systemImage,
                                        accessory: .external)
                        }
                        .buttonStyle(SettingsRowPressStyle())
                        .accessibilityLabel(link.title)
                        .accessibilityHint("Opens in Safari.")
                    }
                }
            }

            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text("Take It Captive is not a substitute for professional care.")
                    .themeText(.caption)
                    .foregroundColor(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(model.appVersion)
                    .themeText(.caption)
                    .foregroundColor(Theme.Colors.muted)
            }
            .padding(.horizontal, Theme.Space.xxs)
        }
    }

    /// Opens the App Store's review page. It only invites a rating: Apple
    /// doesn't allow asking for a set number of stars (guideline 5.6.1).
    private func rateRow(_ url: URL) -> some View {
        Button {
            model.rateAppTapped()
            openURL(url)
        } label: {
            SettingsRow(title: String(localized: "Rate Take It Captive"),
                        subtitle: String(localized: "Leave a review on the App Store"),
                        systemImage: "star",
                        accessory: .external)
        }
        .buttonStyle(SettingsRowPressStyle())
        .accessibilityLabel("Rate Take It Captive")
        .accessibilityHint("Opens the App Store to leave a review.")
    }

    // MARK: - Alerts

    private var restoreAlertTitle: String {
        model.restoreOutcome == .nothingFound
            ? String(localized: "No purchases found")
            : String(localized: "Purchases restored")
    }

    private var restoreAlertBinding: Binding<Bool> {
        Binding(
            get: { model.restoreOutcome != nil },
            set: { isPresented in
                if !isPresented { model.restoreOutcome = nil }
            }
        )
    }
}

// MARK: - Pieces

/// An eyebrow, a glass card holding the rows, and an optional caption under it.
private struct SettingsSection<Content: View>: View {
    let title: String?
    let footer: String?
    let content: Content

    init(_ title: String? = nil, footer: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.footer = footer
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            if let title {
                ThemeEyebrow(title)
                    .padding(.horizontal, Theme.Space.xxs)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(spacing: 0) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // Keeps a pressed row's highlight inside the rounded corners.
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
            .premiumGlass(cornerRadius: Theme.Radius.large)
            if let footer {
                Text(footer)
                    .themeText(.caption)
                    .foregroundColor(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Theme.Space.xxs)
                    .padding(.top, Theme.Space.xxs)
            }
        }
    }
}

/// A row: an SF Symbol in a small gold-tinted glass circle, a title, an
/// optional second line, and an accessory on the trailing edge.
private struct SettingsRow: View {
    enum Accessory {
        case hidden
        case chevron
        case external
        case progress
    }

    let title: String
    let subtitle: String?
    let systemImage: String
    let titleColor: Color
    let accessory: Accessory
    /// Pads the row to full height. Off when the row sits inside a control
    /// (a Toggle) or beside one, which pads itself.
    let insets: Bool

    init(title: String,
         subtitle: String? = nil,
         systemImage: String,
         titleColor: Color = Theme.Colors.textPrimary,
         accessory: Accessory = .hidden,
         insets: Bool = true) {
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.titleColor = titleColor
        self.accessory = accessory
        self.insets = insets
    }

    var body: some View {
        HStack(spacing: Theme.Space.s) {
            SettingsIcon(systemImage: systemImage)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .themeText(.bodyEmphasis)
                    .foregroundColor(titleColor)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle {
                    Text(subtitle)
                        .themeText(.caption)
                        .foregroundColor(Theme.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: Theme.Space.xs)
            accessoryView
        }
        .padding(.horizontal, insets ? Theme.Space.m : 0)
        .padding(.vertical, insets ? Theme.Space.s : Theme.Space.xs)
        .frame(minHeight: insets ? Theme.Space.control : nil)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var accessoryView: some View {
        switch accessory {
        case .hidden:
            EmptyView()
        case .chevron:
            Image(systemName: "chevron.right")
                .font(Theme.Fonts.ui(13, weight: .semibold))
                .foregroundColor(Theme.Colors.muted)
                .accessibilityHidden(true)
        case .external:
            Image(systemName: "arrow.up.right")
                .font(Theme.Fonts.ui(13, weight: .semibold))
                .foregroundColor(Theme.Colors.muted)
                .accessibilityHidden(true)
        case .progress:
            ProgressView()
                .tint(Theme.Colors.gold)
                .accessibilityHidden(true)
        }
    }
}

/// The symbol in a small gold-tinted glass circle.
private struct SettingsIcon: View {
    let systemImage: String
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 32

    init(systemImage: String) {
        self.systemImage = systemImage
    }

    var body: some View {
        Image(systemName: systemImage)
            .font(Theme.Fonts.ui(14, weight: .semibold))
            .foregroundStyle(Theme.Gradients.goldText)
            .frame(width: side, height: side)
            .background {
                ZStack {
                    Circle().fill(Theme.Colors.gold.opacity(0.13))
                    Circle().fill(LinearGradient(colors: [Theme.Colors.goldLight.opacity(0.10), .clear],
                                                 startPoint: .top, endPoint: .center))
                }
            }
            .overlay {
                Circle().strokeBorder(Theme.Colors.gold.opacity(0.3), lineWidth: 1)
            }
            .accessibilityHidden(true)
    }
}

/// The current value of a menu picker, as a small gold-edged glass chip.
private struct SettingsValueChip: View {
    let text: String

    init(text: String) {
        self.text = text
    }

    var body: some View {
        HStack(spacing: Theme.Space.xxs + 2) {
            Text(text)
                .themeText(.callout)
                .foregroundColor(Theme.Colors.goldText)
                .lineLimit(1)
            Image(systemName: "chevron.up.chevron.down")
                .font(Theme.Fonts.ui(11, weight: .semibold))
                .foregroundColor(Theme.Colors.goldText.opacity(0.8))
                .accessibilityHidden(true)
        }
        .padding(.horizontal, Theme.Space.s)
        .frame(minHeight: 34)
        .background(Capsule().fill(Theme.Colors.gold.opacity(0.12)))
        .overlay(Capsule().strokeBorder(Theme.Colors.gold.opacity(0.35), lineWidth: 1))
        .frame(minHeight: Theme.Space.tapTarget)
        .contentShape(Rectangle())
    }
}

/// Minus and plus in one glass capsule, each with a 44 pt target.
private struct SettingsStepper: View {
    let canDecrement: Bool
    let canIncrement: Bool
    let onDecrement: () -> Void
    let onIncrement: () -> Void

    init(canDecrement: Bool, canIncrement: Bool,
         onDecrement: @escaping () -> Void, onIncrement: @escaping () -> Void) {
        self.canDecrement = canDecrement
        self.canIncrement = canIncrement
        self.onDecrement = onDecrement
        self.onIncrement = onIncrement
    }

    var body: some View {
        HStack(spacing: 0) {
            stepButton("minus", enabled: canDecrement, action: onDecrement)
            Rectangle()
                .fill(Theme.Colors.hairlineStrong)
                .frame(width: 1, height: 18)
                .accessibilityHidden(true)
            stepButton("plus", enabled: canIncrement, action: onIncrement)
        }
        .background(Capsule().fill(Theme.Colors.gold.opacity(0.12)))
        .overlay(Capsule().strokeBorder(Theme.Colors.gold.opacity(0.35), lineWidth: 1))
    }

    private func stepButton(_ systemImage: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(Theme.Fonts.ui(14, weight: .bold))
                .foregroundColor(enabled ? Theme.Colors.goldText : Theme.Colors.muted.opacity(0.5))
                .frame(width: Theme.Space.tapTarget, height: Theme.Space.tapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(GoldPressStyle(scale: 0.9, haptic: .off))
        .disabled(!enabled)
    }
}

/// A hairline between rows, starting at the title so the icons stay clear.
private struct SettingsDivider: View {
    @ScaledMetric(relativeTo: .body) private var iconSide: CGFloat = 32

    init() {}

    var body: some View {
        Rectangle()
            .fill(Theme.Colors.hairline)
            .frame(height: 1)
            .padding(.leading, Theme.Space.m + iconSide + Theme.Space.s)
            .accessibilityHidden(true)
    }
}

/// A row lights up a touch under the thumb, with a selection tick.
private struct SettingsRowPressStyle: ButtonStyle {
    init() {}

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Theme.Colors.textPrimary.opacity(configuration.isPressed ? 0.06 : 0))
            .animation(Theme.Motion.press, value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { Haptics.selection() }
            }
    }
}

/// Legal links for Settings.
private enum SettingsLinks {
    struct LegalLink {
        let title: String
        let url: URL
        let systemImage: String
    }

    /// Both addresses live in `LegalLinks`, shared with the paywall.
    static let terms: URL? = LegalLinks.terms
    static let privacy: URL? = LegalLinks.privacy

    static var legal: [LegalLink] {
        var links: [LegalLink] = []
        if let terms {
            links.append(LegalLink(title: String(localized: "Terms of Use"), url: terms, systemImage: "doc.text"))
        }
        if let privacy {
            links.append(LegalLink(title: String(localized: "Privacy Policy"), url: privacy, systemImage: "hand.raised"))
        }
        return links
    }
}

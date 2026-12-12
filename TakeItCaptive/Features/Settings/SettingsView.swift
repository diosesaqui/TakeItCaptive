import SwiftUI
import UIKit
import CaptiveCore

/// Settings (spec, "MVP scope and screens"): SpeakLife row on top, then How
/// Jesus answered, reminders, translation, purchases, crisis resources, and
/// the care disclaimer, legal links and version at the bottom.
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

    private let bodySize: CGFloat = 16
    private let footnoteSize: CGFloat = 13

    init(environment: AppEnvironment) {
        _model = StateObject(wrappedValue: SettingsViewModel(environment: environment))
    }

    var body: some View {
        List {
            bridgeSection
            methodSection
            remindersSection
            translationSection
            purchasesSection
            crisisSection
            aboutSection
        }
        .font(Theme.Fonts.ui(bodySize))
        .foregroundStyle(Theme.Colors.textPrimary)
        .tint(Theme.Colors.gold)
        .scrollContentBackground(.hidden)
        .background(Theme.Colors.night.ignoresSafeArea())
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.Colors.night, for: .navigationBar)
        .preferredColorScheme(.dark)
        .onAppear { model.refresh() }
        // The paywall is a full-screen cover; when it closes, the user may
        // have subscribed, so hide the Premium row and refresh.
        .onChange(of: router.cover) { _, newCover in
            if newCover == nil { model.refresh() }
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
                 ? "Take It Captive Premium is active on this device."
                 : "We couldn't find a Take It Captive Premium purchase for this Apple ID.")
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

    private var bridgeSection: some View {
        Section {
            SpeakLifeBridgeCard(placement: .settings)
                .listRowBackground(Theme.Colors.nightRaised)
        }
    }

    private var methodSection: some View {
        Section {
            Button {
                router.push(.howJesusAnswered)
            } label: {
                navigationRow("How Jesus answered", systemImage: "book.closed")
            }
            .accessibilityLabel("How Jesus answered")
            .accessibilityHint("Shows how Jesus answered every thought with the Word.")
            .listRowBackground(Theme.Colors.nightRaised)
        }
    }

    private var remindersSection: some View {
        Section {
            Toggle(isOn: Binding(
                get: { model.remindersEnabled },
                set: { model.setRemindersEnabled($0) }
            )) {
                Text("Speak it again reminders")
            }
            .accessibilityHint("Sends your verse and declaration back to you through the day.")
            .listRowBackground(Theme.Colors.nightRaised)

            if model.remindersEnabled {
                Picker(selection: Binding(
                    get: { model.hardestHour },
                    set: { model.setHardestHour($0) }
                )) {
                    ForEach(0..<24, id: \.self) { hour in
                        Text(SettingsViewModel.hourLabel(hour)).tag(hour)
                    }
                } label: {
                    Text("When it hits hardest")
                }
                .pickerStyle(.menu)
                .accessibilityHint("Reminders lean toward this time of day.")
                .listRowBackground(Theme.Colors.nightRaised)

                Stepper(value: Binding(
                    get: { model.remindersPerDay },
                    set: { model.setRemindersPerDay($0) }
                ), in: UserSettings.remindersPerDayRange) {
                    Text("\(model.remindersPerDay) times a day")
                }
                .accessibilityLabel("Reminders per day")
                .accessibilityValue("\(model.remindersPerDay) times a day")
                .listRowBackground(Theme.Colors.nightRaised)
            }
        } header: {
            sectionHeader("Reminders")
        } footer: {
            footnote("The more you speak it, the more you answer it. Mark a thought Overcome to stop its reminders.")
        }
    }

    private var translationSection: some View {
        Section {
            Picker(selection: Binding(
                get: { model.translation },
                set: { model.setTranslation($0) }
            )) {
                ForEach(BibleTranslation.allCases, id: \.self) { translation in
                    Text(translation.rawValue).tag(translation)
                }
            } label: {
                Text("Translation")
            }
            .pickerStyle(.menu)
            .listRowBackground(Theme.Colors.nightRaised)
        } header: {
            sectionHeader("Bible")
        } footer: {
            // TODO(licensing): the bundled library carries one text per verse
            // for now. Once NKJV/NIV/ESV licensing is settled, show verses in
            // the chosen translation and update this note.
            footnote("For now, each verse shows in the translation it was written in. We'll use your choice as more translations become available.")
        }
    }

    private var purchasesSection: some View {
        Section {
            if !model.isSubscribed {
                Button {
                    router.showPaywall(.settings)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "crown.fill")
                            .foregroundStyle(Theme.Colors.gold)
                            .accessibilityHidden(true)
                        Text("Get Take It Captive Premium")
                            .foregroundStyle(Theme.Colors.gold)
                        Spacer()
                        chevron
                    }
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("Get Take It Captive Premium")
                .accessibilityHint("Shows the subscription options.")
                .listRowBackground(Theme.Colors.nightRaised)
            }

            Button {
                model.restorePurchases()
            } label: {
                HStack {
                    Text("Restore purchases")
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Spacer()
                    if model.isRestoring {
                        ProgressView()
                            .accessibilityLabel("Restoring")
                    }
                }
                .contentShape(Rectangle())
            }
            .disabled(model.isRestoring)
            .accessibilityLabel("Restore purchases")
            .listRowBackground(Theme.Colors.nightRaised)
        } header: {
            sectionHeader("Premium")
        }
    }

    private var crisisSection: some View {
        Section {
            Button {
                showCrisis = true
            } label: {
                navigationRow("Crisis resources", systemImage: "heart")
            }
            .accessibilityLabel("Crisis resources")
            .accessibilityHint("Shows ways to talk to someone right now.")
            .listRowBackground(Theme.Colors.nightRaised)
        }
    }

    private var aboutSection: some View {
        Section {
            ForEach(SettingsLinks.legal, id: \.title) { link in
                Link(destination: link.url) {
                    HStack {
                        Text(link.title)
                            .foregroundStyle(Theme.Colors.textPrimary)
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.footnote)
                            .foregroundStyle(Theme.Colors.textSecondary)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityLabel(link.title)
                .accessibilityHint("Opens in Safari.")
                .listRowBackground(Theme.Colors.nightRaised)
            }
        } footer: {
            VStack(alignment: .leading, spacing: 10) {
                footnote("Take It Captive is not a substitute for professional care.")
                footnote(model.appVersion)
            }
            .padding(.top, 8)
        }
    }

    // MARK: - Pieces

    private func navigationRow(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .foregroundStyle(Theme.Colors.gold)
                .frame(width: 24)
                .accessibilityHidden(true)
            Text(title)
                .foregroundStyle(Theme.Colors.textPrimary)
            Spacer()
            chevron
        }
        .contentShape(Rectangle())
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.Colors.textSecondary)
            .accessibilityHidden(true)
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(Theme.Fonts.ui(footnoteSize, weight: .semibold))
            .foregroundStyle(Theme.Colors.textSecondary)
            .accessibilityAddTraits(.isHeader)
    }

    private func footnote(_ text: String) -> some View {
        Text(text)
            .font(Theme.Fonts.ui(footnoteSize))
            .foregroundStyle(Theme.Colors.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var restoreAlertTitle: String {
        model.restoreOutcome == .nothingFound ? "No purchases found" : "Purchases restored"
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

/// Legal links for Settings.
private enum SettingsLinks {
    struct LegalLink {
        let title: String
        let url: URL
    }

    /// TODO(legal): Apple's standard EULA is a stand-in. Replace with the
    /// app's own Terms page if there is one, and keep it the same as the
    /// paywall's Terms link and the App Store Connect EULA field.
    static let terms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")

    /// TODO(legal): set the privacy policy URL (required by App Review for
    /// subscription apps; must match App Store Connect). The row is hidden
    /// until this is set.
    static let privacy: URL? = nil

    static var legal: [LegalLink] {
        var links: [LegalLink] = []
        if let terms { links.append(LegalLink(title: "Terms of Use", url: terms)) }
        if let privacy { links.append(LegalLink(title: "Privacy Policy", url: privacy)) }
        return links
    }
}

# Build contract (for the parallel build)

Everyone codes against these names. The files marked **fixed** are the
contract: read them, do not edit them. If you think one must change, say so in
your final report instead.

Fixed files:
- `Packages/CaptiveKit/Sources/CaptiveCore/Models/Models.swift`
- `Packages/CaptiveKit/Sources/CaptiveCore/Protocols/Services.swift`
- `Packages/CaptiveKit/Sources/CaptiveCore/Protocols/AnalyticsEvent.swift`
- `Packages/CaptiveKit/Sources/CaptiveCore/Protocols/Capture.swift`
- `Packages/CaptiveKit/Sources/CaptiveCore/Answers/AnswerLibrary.swift`
- `TakeItCaptive/App/AppEnvironment.swift`
- `TakeItCaptive/App/AppRouter.swift`
- `TakeItCaptive/Services/Subscriptions/SubscriptionService.swift`
- `TakeItCaptive/Services/Speech/SpeechTranscribing.swift`
- `project.yml`

Rules
- iOS 17 deployment target. Claude (through the proxy in `/proxy`) writes
  every answer; there is no on-device model.
- SwiftUI + MVVM + Swift concurrency. Views hold no business logic; view
  models (`@MainActor final class ...: ObservableObject`) call services.
- `CaptiveCore` imports Foundation only. Every type the app uses from it is
  `public`, including its initializers.
- No secrets, no API keys, no paid services. Leave `TODO(...)` comments.
- Never put thought text in analytics. Use `AnalyticsEvent` only.
- Notification `userInfo` key for a thought: `"thoughtID"` (UUID string).
  Notification category id: `"SPEAK_IT_AGAIN"`; trial reminder id: `"trial-ending"`.
- Storage: local Core Data only in v1 (no iCloud).
- SpeakLife App Store URL: `https://apps.apple.com/app/speaklife-bible-affirmations/id1617492998`.
  SpeakLife URL scheme: `speaklife://`.

## Type names each owner provides

Core logic (CaptiveCore)
- `SafetyService(): SafetyChecking`
- `AnswerEngine(library: AnswerLibrary, providers: [AnswerProvider], verses: VerseLookup, deadline: TimeInterval): AnswerProducing` (returns `AnswerOutcome`: `.answered(Answer)` or `.declined(message:)`)
- `LibraryAnswerProvider(library:): AnswerProvider` (never returns nil when the library has pairs)
- `TerrainClassifier(library:)` (`func terrain(for text: String, preferred: [Terrain]) -> Terrain`), `HouseRules`
- `CaptureService(safety:answers:storage:entitlements:settings:analytics:): CaptureHandling`
- `FreeAllowance` (`static let freeCapturesAfterOnboarding = 2`, `static func canCapture(isSubscribed: Bool, postOnboardingCaptures: Int) -> Bool`)
- `BridgePolicy` (`static func shouldShowBridge(afterCaptureNumber: Int) -> Bool` → 3 and 10)
- `ReviewPromptPolicy`
- `ReminderPlanner` (pure scheduling math) — storage/reminders owner

App services
- `ClaudeProxyAnswerProvider(endpoint: URL?, deviceID: String)` with `static var configuredEndpoint: URL?` (Info.plist key `ClaudeProxyURL`); `BibleService.shared: VerseLookup`
- `AnalyticsService.live() -> AnalyticsTracking` (Info.plist key `PostHogAPIKey`; logs only when empty)
- `CoreDataStorageService.shared`, `CoreDataStorageService(inMemory: true)` for previews/tests
- `UserDefaultsSettingsStore(): SettingsStoring` (also `ObservableObject`, publishes `settings`)
- `LocalReminderService(): ReminderScheduling`
- `NotificationDelegate.shared` with `var onOpenReminder: ((UUID) -> Void)?`
- `StoreKitSubscriptionService(analytics:): SubscriptionService`: the two yearly subscriptions, plus the one-time `com.franchiz.takeitcaptive.lifetime` (full access, never offered on the paywall; rule in `PremiumAccess`)
- `OnDeviceSpeechTranscriber(): SpeechTranscribing`

Design system (`TakeItCaptive/DesignSystem`)
- `Theme.Colors.night`, `.nightRaised`, `.gold`, `.goldDim`, `.textPrimary`, `.textSecondary`, `.chainGrey`
- `Theme.Fonts.verse(_ size: CGFloat)` (Playfair Display, falls back to serif), `Theme.Fonts.ui(_ size: CGFloat, weight: Font.Weight = .regular)` (Poppins, falls back to system), `Theme.Fonts.declaration(_ size: CGFloat)`
- `Haptics.tick()`, `.soft()`, `.firm()`, `.heavy()`, `.success()`
- `GoldButton(title: String, isLoading: Bool = false, action: () -> Void)`
- `TypewriterText(_ text: String, charactersPerSecond: Double = 32, hapticTicks: Bool = true, onFinished: (() -> Void)? = nil)`
- `RollingCounter(value: Int, font: Font)`

Features
- `HoldToSpeakMic(declaration: String, onSpoken: (Int) -> Void)` in `Features/SpeakIt` (hold duration ms). Onboarding's "Beat it" screen reuses it.
- `HomeView`, `AnswerView`, `SpeakItView`, `CapturedView`, `HistoryView`
- `CrisisView` (full-screen cover; no paywall, no counter)
- `PaywallView(placement: PaywallPlacement, onFinish: () -> Void)` (handles the one-time fallback offer itself)
- `OnboardingFlowView(onFinish: () -> Void)`
- `SettingsView`, `HowJesusAnsweredView`, `SpeakLifeBridgeCard(placement: BridgePlacement)`, `SpeakLifeOpener.open(placement:analytics:)`

## Storm mode (added Dec 12, 2026)

- `AppRouter.Cover.storm(StormLaunch)` and `AppRouter.startStorm(_:)`; `RootView` shows `StormFlowView`.
- `AppEnvironment`: `stormLibrary`, `stormEngine`, `stormProgress` (`StormProgressStore.shared`), `stormNotifications`.
- `PaywallPlacement.storm`; `StormEntry`; new `AnalyticsEvent` storm cases.
- App Group `group.com.Franchiz.TakeItCaptive`, key `storm.progress.v1` (JSON `StormProgress`), read by the widget.
- URL scheme `takeitcaptive://storm?from=widget`; notification category `STORM_RETURN`, userInfo key `stormReturn`.

## Whose voice is this? and It came back (added Dec 15, 2026)

- `VoiceVerdict` (god, mine, not_mine) and `ThoughtSort` in CaptiveCore; `Answer.verdict`, `Answer.sorted(as:)` (no rebuke unless not_mine).
- `ThoughtRecord.verdict`, `ThoughtRecord.returnDates`, `RecurrenceSummary`. Core Data model `TakeItCaptive 3` (verdict String, returnDates Binary: JSON seconds since 1970).
- `StorageService.recordReturn(thoughtID:at:)`, `CaptureHandling.submit(thought:inputMethod:isOnboarding:sort:)` and `markCameBack(thoughtID:)`.
- `AppRouter.Route.sort(SortBox)` and `replaceTop(with:)`. Home runs the on-device crisis check, then pushes the sort; the sort's answer replaces it.
- Proxy request field `verdict` (optional). For god and mine the proxy asks for no rebuke and a declaration that agrees with the thought.

## Quick Catch (added Dec 15, 2026)

- CaptiveCore: `CatchEntry`, `CaughtThought`, `QuickCatchInbox` (cap 50, text cut at 1000), `QuickCatcher.catchThought` (crisis check first, nothing stored for a crisis), `QuickCatchLink` (`takeitcaptive://catch?from=widget|control`).
- App Group key `quickcatch.inbox.v1` (JSON `QuickCatchInbox`), written by `QuickCatchStore` and the App Shortcut, read by the Quick Catch widget (count only).
- `CatchThoughtIntent` + `TakeItCaptiveShortcuts` ("Catch a thought"), `AppRouter.Cover.quickCatch(CatchEntry)`, `Route.inbox`, `SortBox.inboxItemID` (removed from the Inbox once answered).
- Widget extension: `QuickCatchWidget` (small, circular, rectangular) and, on iOS 18, `QuickCatchControl` (`OpenURLIntent` to the catch link).

## Morning and evening check-ins (added Dec 15, 2026)

- CaptiveCore: `CheckInSlot` (morning, evening), `CheckInPlanner` (times from the waking window, `replacesSpeakReminders`, `suggestedSlot`), `UserSettings.checkInsEnabled` (default on, also for old saved settings).
- Notifications: ids `checkin-morning` and `checkin-evening` (daily repeating), category `CHECK_IN`, userInfo key `checkIn`. While check-ins are on, `AppEnvironment.rescheduleReminders` skips the speak-it-again plan.
- `AppRouter.Route.checkIn(CheckInSlot)`, `openCheckIn(_:)`, `NotificationDelegate.onOpenCheckIn`, `CheckInProgressStore` (last completed date per slot, app defaults).

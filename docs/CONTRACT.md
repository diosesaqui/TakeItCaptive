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
- iOS 17 deployment target. Foundation Models code sits behind
  `#if canImport(FoundationModels)` and `@available(iOS 26, *)`.
- SwiftUI + MVVM + Swift concurrency. Views hold no business logic; view
  models (`@MainActor final class ...: ObservableObject`) call services.
- `CaptiveCore` imports Foundation only. Every type the app uses from it is
  `public`, including its initializers.
- No secrets, no API keys, no paid services. Leave `TODO(...)` comments.
- Never put thought text in analytics. Use `AnalyticsEvent` only.
- Notification `userInfo` key for a thought: `"thoughtID"` (UUID string).
  Notification category id: `"SPEAK_IT_AGAIN"`; trial reminder id: `"trial-ending"`.
- CloudKit container id: `iCloud.com.franchiz.takeitcaptive`.
- SpeakLife App Store URL: `https://apps.apple.com/app/speaklife-bible-affirmations/id1617492998`.
  SpeakLife URL scheme: `speaklife://`.

## Type names each owner provides

Core logic (CaptiveCore)
- `SafetyService(): SafetyChecking`
- `AnswerEngine(library: AnswerLibrary, providers: [AnswerProvider], deadline: TimeInterval): AnswerProducing`
- `CuratedAnswerProvider(): AnswerProvider` (never returns nil when the library has pairs)
- `KeywordTopicClassifier` (`func classify(_ text: String, preferred: [Topic]) -> Topic`)
- `CaptureService(safety:answers:storage:entitlements:settings:analytics:): CaptureHandling`
- `FreeAllowance` (`static let freeCapturesAfterOnboarding = 2`, `static func canCapture(isSubscribed: Bool, postOnboardingCaptures: Int) -> Bool`)
- `BridgePolicy` (`static func shouldShowBridge(afterCaptureNumber: Int) -> Bool` → 3 and 10)
- `ReviewPromptPolicy`
- `ReminderPlanner` (pure scheduling math) — storage/reminders owner

App services
- `FoundationModelsAnswerProvider()`, `ClaudeProxyAnswerProvider(endpoint: URL?)` with `static var configuredEndpoint: URL?` (Info.plist key `ClaudeProxyURL`)
- `AnalyticsService.live() -> AnalyticsTracking` (Info.plist key `PostHogAPIKey`; logs only when empty)
- `CoreDataStorageService.shared`, `CoreDataStorageService(inMemory: true)` for previews/tests
- `UserDefaultsSettingsStore(): SettingsStoring` (also `ObservableObject`, publishes `settings`)
- `LocalReminderService(): ReminderScheduling`
- `NotificationDelegate.shared` with `var onOpenReminder: ((UUID) -> Void)?`
- `StoreKitSubscriptionService(analytics:): SubscriptionService`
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

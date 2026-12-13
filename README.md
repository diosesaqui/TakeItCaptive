# Take It Captive

An iOS app for anxious thoughts. You name the thought, the app answers it with
one verse and one declaration, and you speak the declaration out loud. The
counter goes up and never resets. Name it. Answer it. Beat it.
(2 Corinthians 10:5)

It is a sibling of SpeakLife and a feeder into it: the bridge card after the
3rd and 10th capture, and the top row of Settings, open SpeakLife or its App
Store page.

- App Store name: Take It Captive: Bible Verses
- Subtitle: Answer Every Anxious Thought
- iOS 17 and up, iPhone only, portrait, dark
- No accounts, no Firebase, no RevenueCat. StoreKit 2, Core Data (on the device only, no iCloud in v1),
  PostHog, and an optional Claude proxy.

## Open and run

1. Pull the repo and open `TakeItCaptive.xcodeproj` (Xcode 16 or later).
2. Select the TakeItCaptive target > Signing & Capabilities and set your team.
3. Optional: `cp Config/Secrets.example.xcconfig Config/Secrets.xcconfig`
   and fill in the PostHog project key and the proxy address. That file is
   gitignored; without it the app still builds, analytics only log, and
   answers come from the reviewed library on the device.
4. Build and run on a simulator or device. Cmd-U runs the CaptiveKit tests.

The project uses a folder-synced group, so any file added under
`TakeItCaptive/` joins the app target automatically. `project.yml` is kept
so the project can also be regenerated with XcodeGen
(`brew install xcodegen && xcodegen generate`), which replaces the
committed project.

### Xcode Cloud

`Config/Secrets.xcconfig` is not in git, so Xcode Cloud builds get it from
`ci_scripts/ci_post_clone.sh`, which writes it from the workflow's secret
environment variables `POSTHOG_API_KEY` and `CLAUDE_PROXY_URL` (plain
`https://...` address; optional `POSTHOG_HOST`). The build stops if either
required value is missing.

The scheme uses the StoreKit configuration file
`TakeItCaptive/Resources/Products.storekit`, so purchases, the 3-day trial and
the $19.99 fallback offer work locally without App Store Connect. Use Debug >
StoreKit > Manage Transactions in Xcode to expire, refund or renew.

Entries are saved in a local Core Data store on the device. There is no
iCloud sync in v1; the model is CloudKit-compatible so it can be added later.

## Architecture

SwiftUI + MVVM + Swift concurrency. Views hold no business logic; view models
(`@MainActor final class ...: ObservableObject`) call services through narrow
protocols. `docs/CONTRACT.md` lists every shared name.

```
Packages/CaptiveKit/              Swift package, Foundation only, testable anywhere
  Sources/CaptiveCore/
    Models/                       Topic, AnswerPair, Answer, ThoughtRecord, placements
    Protocols/                    SafetyChecking, AnswerProvider, AnswerProducing,
                                  EntitlementChecking, StorageService, SettingsStoring,
                                  ReminderScheduling, AnalyticsTracking, CaptureHandling,
                                  AnalyticsEvent (typed, never thought text)
    Safety/                       SafetyService (crisis screening, runs first)
    Answers/                      AnswerEngine (Claude, then the reviewed library; house
                                  rules; 8 s deadline), AnswerLibrary (answer_library_v2.json),
                                  LibraryAnswerProvider, TerrainClassifier, HouseRules
    ...                           CaptureService, FreeAllowance, BridgePolicy,
                                  ReviewPromptPolicy, ReminderPlanner
  Tests/CaptiveCoreTests/

TakeItCaptive/                    The app target
  App/                            AppEnvironment (builds the live services once),
                                  AppRouter (NavigationStack path + full-screen covers)
  Services/                       Live implementations of the protocols
    Answers/                      ClaudeProxyAnswerProvider (CLAUDE_PROXY_URL in Config/Secrets.xcconfig),
                                  AnonymousDeviceID (rate limit only)
    Bible/                        BibleService (bundled BSB and RV1909, localized book names)
    Analytics/                    AnalyticsService (POSTHOG_API_KEY in Config/Secrets.xcconfig)
    Storage/                      CoreDataStorageService (NSPersistentCloudKitContainer),
                                  UserDefaultsSettingsStore
    Reminders/                    LocalReminderService, NotificationDelegate
    Subscriptions/                SubscriptionService protocol, StoreKitSubscriptionService
    Speech/                       OnDeviceSpeechTranscriber (audio never stored)
  DesignSystem/                   Theme, Haptics, GoldButton, TypewriterText, RollingCounter
  Features/                       Home, Answer, SpeakIt, Captured, History, Onboarding,
                                  Paywall, Settings (+ How Jesus answered), Crisis, Bridge
  Resources/                      Info.plist, entitlements, PrivacyInfo.xcprivacy,
                                  Assets.xcassets, Products.storekit
```

How the pieces fit:

- `AppEnvironment` is the only place concrete types are named. Swapping
  StoreKit for RevenueCat, or adding an answer provider, touches that file and
  the new type only.
- `CaptureService.submit` runs `SafetyService` first. A crisis verdict routes
  to `CrisisView` (no answer, no counter, no paywall), and no screen can skip
  the check.
- `AnswerEngine` asks Claude through the proxy (8 s), then falls back to the
  reviewed library (`answer_library_v2.json`), chosen on device by terrain and
  relevance. Written lines that break the house rules (per language) are
  replaced by the reviewed line for their terrain; a decline stays a decline.
  Claude returns only a USFM reference: verse text always comes from the
  bundled public-domain Bible (BSB / RV1909).
- Every settings change, capture, Overcome toggle, purchase and launch calls
  `AppEnvironment.rescheduleReminders()` (rolling window under iOS's 64
  pending notifications).
- Analytics go through `AnalyticsTracking.track(_:)` with the typed
  `AnalyticsEvent` enum only. No thought text ever reaches analytics or logs.

## Localization (English and Spanish)

The app follows the phone's language; Settings > Language opens the iOS
per-app language page, so the app can run in Spanish on an English phone.

- Interface text: `TakeItCaptive/Resources/Localizable.xcstrings` (String
  Catalog, English source, Spanish written natively with "tú"). Write every
  user-facing string as a `Text` literal or `String(localized:)`; a component
  that takes a plain `String` gets `String(localized: "...")` at the call
  site. Counts use the catalog's plural variations ("%lld thoughts taken
  captive"), never `count == 1 ? ... : ...`.
- Display name and permission texts: `Resources/InfoPlist.xcstrings`
  ("Cautivo" in Spanish).
- Verses: always through `BundledVerse` / `BibleService` (BSB in English,
  RV1909 in Spanish, book names in that language); never typed into code.
- CaptiveCore holds no user-facing text (topic names, crisis copy and the
  example thoughts live in the app's catalog). Terrain and topic raw values
  stay English.
- CI: `python3 scripts/check_strings.py` fails when a key has no Spanish
  value, is not marked translated, is stale, or its format specifiers differ
  from the English (`.github/workflows/strings.yml`).
- Test with Xcode's double-length pseudolanguage and the largest Dynamic
  Type size. A native Spanish-speaking believer reviews every Spanish string
  before launch.

## Tests

- Package tests: `cd Packages/CaptiveKit && swift test`
  (safety detection, the answer fallback chain, the free allowance, reminder
  planning, bridge and review policies).
- In Xcode: Cmd-U runs the same tests through the app scheme.
- Purchases: run the app with the StoreKit configuration file.

## Before launch

Apple Developer portal
- [x] App ID `com.Franchiz.TakeItCaptive` (created). No extra capabilities
      are needed: v1 has no iCloud, and reminders are local notifications.
- [ ] Set the team in `project.yml` (`DEVELOPMENT_TEAM`).

App Store Connect
- [ ] App record "Take It Captive: Bible Verses", subtitle "Answer Every
      Anxious Thought".
- [ ] Subscription group "Take It Captive Premium" with two auto-renewable
      yearly products:
  - `com.franchiz.takeitcaptive.annual`: $29.99/year, introductory offer
    3-day free trial.
  - `com.franchiz.takeitcaptive.annual.fallback`: $29.99/year, introductory
    offer pay up front $19.99 for the first year.
- [ ] One-time purchase (non-consumable) `com.franchiz.takeitcaptive.lifetime`, "Lifetime",
      $99.99. Unlocks everything for good. It is not on the paywall; people
      get it with App Store codes. Submit it with the first app version that
      has the `PremiumAccess` code.
- [ ] Keep `Products.storekit` in step with those products.
- [ ] App Privacy label matching `PrivacyInfo.xcprivacy` (product interaction
      and purchase history for analytics; thought text sent to the Claude proxy
      for one answer, not stored; nothing linked to identity; no tracking).
- [ ] Privacy policy URL and Terms (EULA) URL, and set the same links in
      Settings (`SettingsLinks` in `SettingsView.swift`) and on the paywall.
- [ ] Description states that the app is not a substitute for professional care.

Services and keys (nothing secret goes in the app)
- [x] Deploy the Claude proxy (`proxy/`, Cloudflare Worker; see
      proxy/README.md), set its `ANTHROPIC_API_KEY` secret, then set
      `CLAUDE_PROXY_URL` in `Config/Secrets.xcconfig`.
- [ ] Create the PostHog project and set `POSTHOG_API_KEY` (and
      `POSTHOG_HOST` for the EU cloud) in `Config/Secrets.xcconfig`. The
      `posthog-ios` package is already linked (session replay off, text masked).
- [ ] Add the Meta SDK for install, trial-start and subscribe events
      (Aggregated Event Measurement, no tracking prompt).

Assets
- [x] Fonts: Playfair Display and Poppins (OFL, from Google Fonts) in
      `Resources/Fonts`, listed under `UIAppFonts` in `Info.plist`.
- [x] App icon: 1024 x 1024 PNG, no transparency, in
      `Assets.xcassets/AppIcon.appiconset` (dark and tinted variants optional).
- [ ] SpeakLife's icon in `Assets.xcassets/SpeakLifeIcon.imageset` for the
      bridge card.

Open questions from the spec
- [ ] Trademark search for "Take It Captive" in Classes 9 and 41.
- [ ] Bible translation licensing: which of NKJV, NIV and ESV may ship in a
      paid app, at what cost. Until then the library shows one text per verse
      (see `TODO(licensing)`).
- [ ] Minimum iOS: iOS 17 with the Claude proxy on older phones (current
      setup), or iOS 26 only.
- [ ] Keep the Take It Captive pillar inside SpeakLife too, or move it fully
      to this app.
- [ ] Ship under DiosEstaAqui LLC on the same developer account.

Also open in code: search for `TODO(` (for example `TODO(intl)` for crisis
lines outside the US, `TODO(legal)`, `TODO(assets)`, `TODO(attribution)`).

## Storm mode

Face a thought as a cinematic storm and break it by speaking declarations out
loud. See `docs/STORM_MODE.md` (how it fits together, defaults you can change)
and `docs/STORM_ASSETS.md` (where the four video loops, stills and sounds go).

Setup on top of the steps above:

1. Signing & Capabilities: set your team on both targets, TakeItCaptive and
   TakeItCaptiveWidget, and make sure App Groups shows
   `group.com.Franchiz.TakeItCaptive` ticked on both (automatic signing
   registers it; otherwise create it in the Apple Developer portal).
2. Redeploy the proxy (`cd proxy && npx wrangler deploy`) so storms can be
   written by Claude. Until then storms come from the reviewed library.
3. Drop the processed loops into `TakeItCaptive/Resources/Storm/`.

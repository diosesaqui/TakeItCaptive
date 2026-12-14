# Storm mode

Spec: Franchiz's Claude Doc "Storm mode for Take It Captive" (Dec 11, 2026).
The player faces a thought as a storm and breaks it with declarations spoken
out loud. Every storm broken counts as one thought taken captive.

## Where things live

| Part | Files |
| --- | --- |
| Rules, matching, sky clock, house rules, library, engine (Foundation only, tested) | `Packages/CaptiveKit/Sources/CaptiveCore/Storm/` |
| Tests | `Packages/CaptiveKit/Tests/CaptiveCoreTests/Storm*.swift` |
| Flow (allowance, safety, writing the storm, recording a win) | `TakeItCaptive/Features/Storm/Flow/` |
| The round, end screen, share card | `TakeItCaptive/Features/Storm/Round/` |
| SpriteKit scene, lightning, rain, crack reveal, haptics, sound hooks | `TakeItCaptive/Services/Storm/Effects/` |
| On-device speech + loudness metering | `TakeItCaptive/Services/Storm/Listening/` |
| Home sky backdrop | `TakeItCaptive/Features/Storm/Sky/` |
| Storm notifications, deep link, progress store, Claude storm provider | `TakeItCaptive/Services/Storm/` |
| Widget extension | `TakeItCaptiveWidget/` |
| Fallback library (9 storms x 25 pairs, EN and ES) | `TakeItCaptive/Resources/storm_library.json`, checked by `scripts/check_storm_library.py` |
| Proxy `storm` request type | `proxy/src/index.ts`, `proxy/src/stormPrompts.ts` |

## Entry points

- Answer screen: "Face it as a storm" under "Speak it".
- Home: the sky behind the counter shows the current stage; the sky capsule
  (or the open sky) starts a round on today's storm.
- Widget (`takeitcaptive://storm?from=widget`) and the three storm
  notifications open the same way.
- A storm belongs to the day it was started (`StormDay`, the phone's own time
  zone). On a new day those three ask "What storm are you facing today?"
  first (`StormTodayView`): pick a storm, name it (subscribers, written by
  Claude), or face the last one again with new declarations.

## Defaults for the Doc's open questions (change them in one place)

- Free players get one library storm a day; Claude storms are for
  subscribers. `StormAllowance`. "Speak again" after a loss is free.
- One storm broken counts as 1 thought taken captive. A storm faced from a
  new answer stores that thought; any other storm adds 1 to the Home counter
  (`StormProgress.uncountedWins`).
- Thunder and rain: placeholder hooks only, no licensed audio. See
  `docs/STORM_ASSETS.md`.

Other choices made while building:
- Comeback round: a player whose last win was 48 hours or more ago
  (`StormSky.comebackAfter`) gets one fewer strike and "The storm had to bow.
  Welcome back."
- Storm notifications fire at the onboarding "hardest hour", the first time
  that hour comes round after each threshold, only when reminders are on.
  Once someone has played a storm, they replace the daily "speak it again"
  reminders (`AppEnvironment.rescheduleReminders`).
- `lastSpokenAt` lives in the App Group's UserDefaults, not Core Data, because
  the widget extension has to read it (`StormProgressStore`).
- Loudness bands start at -24 dBFS (strong) and -15 dBFS (full):
  `LoudnessBand.Calibration`, to be set on a real iPhone.

## Analytics (PostHog)

`storm_started` (source library|claude, storm, entry, is_comeback),
`strike` (loudness_band), `storm_won` (score, seconds_left, strikes,
is_comeback), `storm_lost`, `widget_tapped` (sky),
`storm_notification_opened` (kind). No storm text is ever sent.

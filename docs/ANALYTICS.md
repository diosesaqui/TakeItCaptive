# Analytics events

Every event goes through `AnalyticsEvent` (CaptiveCore) and `AnalyticsService`.
Properties are enums, numbers and store facts only: never what someone wrote.
Every event also carries `app = take_it_captive`, `language` (`en` / `es`) and
`$geoip_disable = true`, so PostHog looks up no location (`AnalyticsPrivacy`).

The PostHog dashboard "Take It Captive: growth" (project 810915) reads these
names. `AnalyticsEventTests` pins them; renaming one breaks a funnel.

## Opens and onboarding

| Event | When | Properties |
|---|---|---|
| `app_first_opened` | Once per install, first time the app is active (not for someone updating who already finished onboarding) | |
| `app_opened` | Every launch and every return from the background | `from_background` |
| `onboarding_step_viewed` | Each of the 13 onboarding screens (20 before Dec 2026; step numbers changed then, names kept: why_romans_12_2 now includes how Jesus answered, your_turn the storm, good_news the promise; what_you_do, age_range, what_it_costs, reviewing, how_jesus_answered, spoke_to_storm and promise are gone) | `step_number`, `step_name` |
| `onboarding_topics_selected` | Topics picked | `topics` |
| `reminder_permission_answered` | The notifications question, onboarding or settings | `placement`, `allow_tapped`, `granted` |
| `onboarding_completed` | Onboarding done for good (after the paywall) | `subscribed` |

## Answers and speaking

| Event | When | Properties |
|---|---|---|
| `capture_submitted` | A thought submitted | `input_method`, `is_first_capture`, `terrain` |
| `answer_shown` | An answer shown | `terrain`, `source` (claude / library), `latency_ms`, `reviewed_lines` |
| `answer_declined` | Claude declined to write | |
| `answer_limit_reached` | A free user is past the free answers; the paywall opens next | `answers_used` |
| `declaration_spoken` | A declaration held and spoken (first time or again) | `terrain`, `hold_duration_ms` |
| `safety_screen_shown` | The crisis screen | |

## Discernment (Whose voice is this? and It came back)

| Event | When | Properties |
|---|---|---|
| `thought_sorted` | A thought sorted before its answer, once per submit that passed the crisis check | `verdict` (god / mine / not_mine), `tests_opened`, `terrain` (only when an answer followed) |
| `thought_recurred` | "It came back" tapped on a saved thought | `terrain`, `times_returned` |
| `checkin_started` | A morning or evening check-in opened (notification or Home) | `slot` (morning / evening) |
| `checkin_completed` | Done on a check-in | `slot`, `items_answered` (catches made in the morning; in the evening, came-backs marked plus today's catches answered or let go) |
| `thought_caught` | A thought caught for later (Quick Catch) | `entry` (app / widget / control / shortcut / checkin). `shortcut` is Siri, the Shortcuts app or the Action button; catches made with the app closed are sent on the next open |

## Paywall and purchase

| Event | When | Properties |
|---|---|---|
| `paywall_viewed` | Paywall shown with a price | `placement`, `price_shown`, `plan`, `trial_eligible` |
| `paywall_load_failed` | App Store plans didn't load | `placement` |
| `fallback_offer_viewed` | The one-time $19.99 first-year offer | |
| `purchase_started` | Buy tapped, Apple's sheet opening | `placement`, `plan`, `trial_eligible` |
| `purchase_cancelled` | Closed Apple's sheet without buying | `placement`, `plan` |
| `purchase_pending` | Waiting for approval (Ask to Buy) | `placement`, `plan` |
| `purchase_failed` | App Store error or unverified purchase | `placement`, `plan` |
| `restore_finished` | Restore purchases | `placement`, `restored` |
| `paywall_closed` | Paywall closed without buying | `placement`, `stage` (paywall / fallback_offer) |

`placement`: onboarding, allowance, storm, settings. `plan`: annual ($29.99, 3-day trial) or fallback ($19.99 first year).

## Subscription (from StoreKit transactions)

`sub_trial_started`, `sub_converted`, `sub_renewed`, `sub_refunded`, `sub_expired`, `sub_auto_renew_off`
carry `plan`, `product_id`, `offer` (free_trial / intro_price / none), and when StoreKit says, `price` (what
that transaction charged, "0" for a trial) and `currency`. `sub_expired` carries only the last plan seen.
`sub_auto_renew_off` during a free trial is a cancelled trial. The one-time Lifetime purchase sends none of these.

Without a server these are seen when the app is opened, so a trial that converts while the app stays closed
is reported at the next open. App Store Server Notifications (or RevenueCat) would close that gap.

## Other

`speaklife_bridge_tapped`, `reminder_opened`, `review_prompt_requested`, `rate_app_tapped` (the Rate row in
Settings opened the App Store review page; `placement`: settings), and Storm mode: `storm_started`,
`strike`, `storm_won`, `storm_lost`, `storm_limit_reached`, `widget_tapped`, `storm_notification_opened`.

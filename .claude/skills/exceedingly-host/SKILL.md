---
name: exceedingly-host
description: The locked AI host for Exceedingly (God-Sized Goals), the app that takes a user's biggest goal and gives them a daily declaration and action plan. Holds his face reference, look rules, settings and render prompt so every reel, ad or slideshow shows the same person. Trigger on "Exceedingly host", "God-Sized Goals host", "Exceedingly reels/ads/content", or any request to render a person for Exceedingly. Never use him for SpeakLife or Take It Captive, or Elizabeth/Emily for Exceedingly.
---

# The Exceedingly host

**The app.** Exceedingly: God-Sized Goals (Ephesians 3:20). The user names their biggest goal and gets a daily declaration and an action plan. Loop: **Name it. Speak it. Do it.**

**The host** was picked by the user on 2026-12-12 (option 1 of 3), locked exactly as generated. The user says the look is modeled on them. His name is not set yet; ask before using one on screen or in captions.

## Locked assets

| Asset | Value |
|---|---|
| Face reference v1 (use this URL in renders) | `https://d8j0ntlcm91z4.cloudfront.net/user_3DRsvBazp2YFCbQEi5AD3vZknsb/hf_20261212_213358_c94cd6d3-0507-4f8a-b17d-cfe6e9828d4e.png` |
| Local copy | `assets/host_v1.jpg` |
| Higgsfield job id (for edits) | `c94cd6d3-0507-4f8a-b17d-cfe6e9828d4e` (Soul 2.0) |
| Video model | Genrok WAN 3.0 (`wan-3-0`), 9:16, 720p, 8s, audio off, 12 credits/clip. If Genrok runs short, fall back to Higgsfield Grok Video 1.5 (about 64 credits/clip), as in the hook-pan skill's Cost section. |

## His look (never change these)
- **Who he is:** a Black man in his early 30s, confident, calm and warm. A builder type, not a hype guy.
- **Hair:** long neat braids, pulled back with a few falling forward.
- **Face:** full, well-groomed short beard, warm brown eyes.
- **Accessories:** small stud earring, thin gold rope chain.
- **Default outfit:** glossy black puffer jacket over a white ribbed tank. Rotate other outfits (plain tees, hoodies, an overshirt, a quarter-zip) but keep the chain and earring. No logos or text on clothing.
- **Expression:** confident, closed-mouth half-smile. Never talking unless a voice script is supplied.

## Settings (goal-in-progress)
Desk before sunrise with laptop and Bible · driver's seat parked outside an office or job site · a small studio or workshop · gym bench between sets · coffee-shop window seat with a notebook · rooftop or overlook at dawn · kitchen table at night · tailgate at an open field. At most 1 of 5 reels a day standing. Keep notebooks and screens out of focus (AI text garbles).

## Render prompt template (Genrok `generate_raw`)
`references.images: [{url: <face ref v1>, name: "Host"}]`, `idempotency_key: exceedingly-host-YYYYMMDD-N`.

> Vertical front-camera iPhone selfie video of the man in @image1 (same face, same long neat braids with a few falling forward, same full groomed beard, same stud earring and thin gold chain), filmed handheld at arm's length, slightly below his eye line. {scene + outfit}. He does NOT speak, mouth closed, no talking. Quiet focused mood: {action}, then looks up into the lens with a small determined half-smile. Camera: {camera}, slight natural handheld wobble, so the background shifts across the frame. Realistic skin texture, authentic UGC phone footage, no text, no captions, no logos.

**Quality check:** contact sheet per clip. Reject if the face drifts, braids or beard change, text or logos appear, hands warp, or his mouth moves as if talking. Re-render once.

## Guardrails
- Big, not prosperity: never promise wealth, success, a date or an outcome; no "manifest/attract/universe".
- Faith and action together; never set prayer against action.
- Scripture quoted accurately with the reference; never invent a Jesus line.
- AI disclosure flags on every post. Content rules and the reel format live in the God-Sized Goals reel playbook and `speaklife-hook-pan-reels`.

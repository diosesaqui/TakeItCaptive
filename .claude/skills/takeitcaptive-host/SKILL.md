---
name: takeitcaptive-host
description: Emily, the locked AI host for Take It Captive (iOS app that turns one anxious thought into one verse and one declaration to speak out loud). Holds her face reference, look rules, render prompt and voice so every reel, ad or slideshow shows the same person. Trigger on "Emily", "Take It Captive host", "TakeItCaptive avatar", "Take It Captive reels/ads/content", or any request to render a person for Take It Captive. Never use Elizabeth (SpeakLife's host) for Take It Captive, or Emily for SpeakLife.
---

# Emily, the Take It Captive host

**The app.** Take It Captive is an iOS app. You name an anxious thought, and it gives you one verse and one declaration to speak out loud. The name comes from 2 Corinthians 10:5, "taking every thought captive to the obedience of Christ."

**Emily is the face of the app.** Keep her the same person in every asset. She must never be confused with Elizabeth, SpeakLife's host.

## Locked assets

| Asset | Value |
|---|---|
| Face reference v1 (use this URL in renders) | `https://d8j0ntlcm91z4.cloudfront.net/user_3DRsvBazp2YFCbQEi5AD3vZknsb/hf_20261212_065311_175437bb-da1b-4e83-9e78-d5082ecb5ad9.png` |
| Local copy | `assets/emily_v1.jpg` |
| Higgsfield job id (for edits) | `175437bb-da1b-4e83-9e78-d5082ecb5ad9` (Soul 2.0) |
| Video model | Genrok WAN 3.0 (`wan-3-0`), 9:16, 720p, 8s, audio off. 12 credits per clip. If Genrok runs short, fall back to Higgsfield Grok Video 1.5 (about 64 credits/clip), as in the hook-pan skill's Cost section. Seedance refuses face references. |

## Her look (never change these)
- **Who she is:** a woman in her late 20s with an athletic, natural, approachable vibe. She looks like a real creator, not a model.
- **Hair:** honey-blonde, worn in a high ponytail with loose face-framing strands. If a scene needs a different style, keep it honey-blonde.
- **Face:** light freckles, hazel-green eyes, soft natural brows and minimal makeup.
- **Skin:** sun-kissed, with real texture.
- **Default outfit:** a sage-green athletic half-zip. Rotate outfits from scene to scene, but always fitted and athletic or casual (plain tees, hoodies, leggings, a denim jacket). Never show logos or text on clothing. AI-generated text comes out garbled.
- **Expression:** calm and warm, with a faint closed-mouth smile. She is never talking unless a voice script is supplied.

## How she differs from Elizabeth (SpeakLife)
| | Emily | Elizabeth |
|---|---|---|
| Hair | Honey-blonde ponytail | Long dark hair, worn down |
| Vibe | Athletic, outdoorsy, morning light | Cozy, soft, reflective |
| Settings | Floor after a stretch, a walk, a trail, the gym parking lot, the kitchen after a run, a porch at sunrise | Car, bed, couch, café, lake |

## Render prompt template (Genrok `generate_raw`)
Pass `references.images: [{url: <face ref v1>, name: "Emily"}]` and an `idempotency_key` of the form `takeitcaptive-emily-YYYYMMDD-N`. The prompt:

> Handheld front-camera selfie video of the woman in @image1, same face, same honey-blonde high ponytail with loose face-framing strands, same freckles and hazel-green eyes, natural minimal makeup. She wears {outfit}. {scene + action}. She is not talking; her mouth stays closed with a faint soft smile. {camera}. Realistic skin texture, natural colors, no text, no logos, no phone visible.

**Quality check:** check a contact sheet for every clip. Reject a clip if the face drifts from the reference, the hair isn't honey-blonde, any text or logo appears, there are extra fingers, or her mouth moves as if talking. Re-render a rejected clip once.

## Content guardrails
- The app's promise is small and honest: **one thought, one verse, one declaration.** Don't promise that anxiety disappears or claim any medical or clinical outcome.
- When a post touches heavy anxiety, include a line pointing people to a counselor or someone they trust too.
- Scripture must be quoted accurately, with the reference.
- AI disclosure flags stay on for every post (IG/TikTok `isAiGenerated`, YouTube `containsSyntheticMedia`).
- The hook-pan reel format (`speaklife-hook-pan-reels`) works for her too. Swap in Emily's face reference and the app's CTA.

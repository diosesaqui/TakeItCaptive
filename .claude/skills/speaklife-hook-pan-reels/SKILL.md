---
name: speaklife-hook-pan-reels
description: Make and schedule SpeakLife "hook-pan" reels — silent 8s selfie clips of Elizabeth (the locked AI host) with a slow handheld orbit, a 4-line confession hook burned in at the top, a soft piano bed, a deep numbered-confession caption, and a comment-keyword auto-DM that sends a declaration. Default cadence is 5 reels a day across Instagram, TikTok, YouTube Shorts, Threads and X via Blotato. Trigger on "hook pan reels", "make today's 5 reels", "5 a day", "next day's hook reels", "embarrassed to admit reels", "selfie pan reels", or any request to batch-produce or schedule this format.
---

# SpeakLife hook-pan reels

The format copies a proven organic reel: a quiet, reflective selfie with a slow camera orbit, no talking. The **hook overlay** stops the scroll, and the **caption** carries the story. The hook ends on a curiosity gap ("And I'm embarrassed to admit:"), which pushes people to open the caption.

## Locked assets

| Asset | Value |
|---|---|
| Host | Elizabeth (see `speaklife-content-engine` for full identity) |
| Face reference **v2** (tamed brows; use this, not v1) | `https://d8j0ntlcm91z4.cloudfront.net/user_3DRsvBazp2YFCbQEi5AD3vZknsb/hf_20261212_051958_7b562e13-f594-4338-ab5a-6cb45183cfa6.png` (Higgsfield image job `7b562e13-f594-4338-ab5a-6cb45183cfa6`) |
| Piano bed | `https://d8j0ntlcm91z4.cloudfront.net/user_3DRsvBazp2YFCbQEi5AD3vZknsb/hf_20261212_043112_e2f230bc-690e-4095-bdaa-1802ff5935d4.mp3` (30s, ElevenLabs Music v2.5 via Higgsfield). Make a fresh one every week or two so audio doesn't repeat. |
| Overlay script | `scripts/hook_overlay.py` (Inter Bold, white + black stroke, top-centered, auto-shrinks) |
| Blotato accounts | IG `49725` (@speaklifeapp) · TikTok `44189` (@speaklife.app) · YouTube `38151` (Devotionals playlist `PLqc67EVyk2hmhzSSWt83dRj24nMKOOqWs`) · Threads `7023` · X `19271` |

## Generator choice (tested 2026-12-12)

| Model | Where | Cost / 8s | Use for |
|---|---|---|---|
| **WAN 3.0** (`wan-3-0`) | Genrok `generate_raw` | **12 credits** | Default. Close to Grok, colorful backgrounds, strong orbit. |
| Grok Video 1.5 (`grok_video_v15`) | Higgsfield `generate_video` | 64 credits | Hero posts. Most natural. 720p max with a face reference. |
| Seedance (any) | Genrok | — | Don't use. Refuses Elizabeth's face reference (`content_refused`). |
| Blotato templates | Blotato | — | Don't use for generation. The selfie template forces narration; the story template letterboxes. Use Blotato only to post. |

## Daily cadence (ET)

5 reels a day at **8:00 AM · 11:00 AM · 1:00 PM · 4:00 PM · 8:00 PM**. Each reel goes to all 5 accounts at the same time.

## Step 1 — Write the batch file

Write `batch_YYYY-MM-DD.json` (see `templates/batch_example.json`) with one entry per reel:

- **theme**: one battle per reel. Rotate: anxiety/peace, shame/condemnation, provision/money, overthinking/thoughts, identity/worth, fear of the future, rejection/loneliness, sleep, purity, waiting/hope, anger/offense, health (careful, see guardrails). No repeats within 3 days.
- **hook**: 4 lines split with `|`, each about 34 characters or fewer. The pattern:
  1. Time span + what they tried ("I begged God for peace for 3 years.")
  2. "Nothing changed" beat ("Nothing changed. Then I read")
  3. The turn, pointing at Jesus / a verse ("how Jesus actually prayed.")
  4. The curiosity gap (the "closer"): an open loop that sends people to the caption. Pick it from the 25 in `templates/hook_closers.md`, which all say "I'm about to admit something real." **"Embarrassed" at most once per day. No closer twice in a day, and none reused within 5 days.** Store it in the reel's `closer` field. The approved example hooks at the bottom of that file set the quality bar.
  Also vary lines 1–3: not every hook needs "X years" + "Then I read". Mix in a question ("Why does God feel silent at 2am?"), a contrast ("I knew the verses. I still panicked."), or a Jesus fact ("Jesus never asked God to calm the storm.").
  The caption's opening line ("After 2 years of…, here's what I'm admitting:") should also echo that reel's line 4, not repeat the same phrase every time.
- **scene**: outfit + setting + **pose/action** + light. Never repeat an outfit within a week. No phone visible (it's a selfie). No logos or brands.
  - **Vary the pose. At most 1 of the 5 reels per day may be standing.** The rest are sitting, lying or doing something. Rotate through:
    - Sitting in the driver's seat of a parked car, seatbelt off, window light on her face, parking lot or trees outside
    - Sitting on a wooden dock at a lake, knees pulled up, water and trees behind her
    - Lying in bed propped on pillows, white sheets, soft morning or lamp light, hair spread on the pillow
    - Curled up on a couch under a knit blanket, warm lamp, mug in one hand
    - In a café booth by the window, latte on the table
    - On a porch step or front stoop, elbows on knees
    - On a bedroom floor against the bed, journal and open Bible beside her
    - Sitting on a kitchen counter at night, under-cabinet lights
    - Passenger seat on a road trip (car parked, nobody driving), open field outside
    - On a park bench or picnic blanket
    - Walking slowly (gentle bob in the frame), only occasionally
  - **Vary the action/beat too**, not only "looks up, then smiles": e.g. tucks hair behind her ear, pulls the blanket up, sips coffee and looks away, rests her cheek on her knee, lets out a slow breath and closes her eyes, glances out the car window, lowers the mug and looks back with a small smile. Write it into `scene` as one or two beats; the prompt's default expression line is only the fallback.
  - Camera stays an arm's-length front-camera selfie with a slow orbit/drift. In tight spaces (car, bed) make it a gentle sideways drift or tilt instead of a full orbit.
- **caption**: the reference format, a numbered confession:
  - Opener: "After [time] of [struggle], here's what I'm admitting:"
  - 6–7 numbered beats: the failed approach → the verse where Jesus SPEAKS to the thing → the reframe (we speak to the storm, we don't describe it to God) → what she says out loud now (an actual quoted declaration) → honest line ("some nights my voice shakes") → identity close.
  - Closing paragraph: "you're not alone" + the one-line reframe.
  - CTA: `Comment "KEYWORD" and I'll send you the declaration…`
- **keyword**: one distinctive word that people won't type by accident. ✅ PEACE, NOSHAME, PROVIDE, CAPTIVE, BELOVED. ❌ LOVED, FREE, YES, AMEN (too common).
- **dm**: the declaration sent by the auto-DM (≤640 characters, scripture-cited, first person, authority not begging; see `speaklife-declarations`).
- **Promise = delivery.** The caption's CTA must promise exactly what `dm` contains and nothing else. If the caption says "the declaration I say every night", the DM opens with that declaration, and it matches the line quoted in the caption. Never promise a PDF, guide, plan, prayer list or anything the DM doesn't hold. Before scheduling, read each caption CTA next to its `dm` and fix any mismatch.
- **CTA per platform.** Instagram: `Comment "KEYWORD" and I'll send you …` (the automation answers comments and DMs). TikTok can't auto-DM, so its caption says `DM "KEYWORD" to @speaklifeapp on Instagram and I'll send you …` (the Instagram message-received trigger delivers it). YouTube: drop the CTA. Threads/X: no CTA.
- **short**: 2–3 line version for X (≤280 characters) and Threads (≤500).
- **yt_title**: ≤100 characters, ends with `#shorts`.
- **tags_ig**: **max 5** hashtags (Instagram rejects more). **tags_tt**: up to 8.

Keyword automations persist. Before creating one, check `blotato_list_automations`. If the keyword already exists, reuse it and don't create a duplicate.

## Step 2 — Render (Genrok WAN 3.0)

For each reel, call `generate_raw` with `model: wan-3-0`, `aspect_ratio: 9:16`, `resolution: 720p`, `duration: 8`, `audio: false`, `references.images: [{url: <face ref v2>}]`, a unique `idempotency_key` (`speaklife-hookpan-YYYYMMDD-rN`), and this prompt with `{scene}`, `{action}` and `{camera}` filled in:

```
Vertical front-camera iPhone selfie video of the woman in @image1 (same face, same slim neatly groomed eyebrows, long straight jet-black hair), filmed handheld at arm's length, slightly below her eye line. {scene} She does NOT speak, mouth closed, no talking. Quiet reflective mood: {action} — ending with a soft, vulnerable half-smile back into the lens. Camera: {camera}, slight natural handheld wobble, so the background shifts across the frame. Realistic matte skin texture, authentic UGC phone footage, no text, no captions.
```

Fill-ins:
- `{scene}`: outfit + setting + pose (sitting / lying / curled up; see the rotation above).
- `{action}`: 1–2 small beats. Fallback: "she looks into the lens with a small knowing half-smile, then slowly glances off to the side as if remembering something and presses her lips together".
- `{camera}`: open spaces → "slow smooth handheld orbit, the phone drifts gently from her left to her right around her face"; car/bed/couch → "gentle slow sideways drift and slight tilt of the phone".

Fire all 5 in parallel. Renders take about 2–4 min. Poll `get_raw_generation` every ~60s. A failed run refunds its credits.

## Step 3 — Finish

1. Download each output (`ouizoqulytewpbstzqah.supabase.co`, allowed in the Default environment).
2. Look at a contact sheet (`ffmpeg -vf "fps=1,scale=240:-1,tile=8x1"`). Reject: talking mouth, warped face, phone/hands in frame, brows gone bushy again, text artifacts. Re-render rejects once.
3. Burn in the hook and music:
   `python3 scripts/hook_overlay.py raw.mp4 final.mp4 "<hook with |>" piano.mp3`
4. Check one frame for overlay margins.

## Step 4 — Upload and schedule (Blotato)

1. `blotato_create_presigned_upload_url` → `curl -X PUT -H "Content-Type: video/mp4" --data-binary @final.mp4 <presignedUrl>` → use `publicUrl`.
2. `blotato_create_post` per account with `scheduledTime: YYYY-MM-DDTHH:MM:00-05:00` (ET; use `-04:00` during daylight saving):
   - **Instagram**: `mediaType: reel`, `shareToFeed: true`, `isAiGenerated: true`, caption + `tags_ig` (≤5).
     - **Trial reels (A/B testing):** when a reel has `ig_trial: true`, also pass `trial: {graduationStrategy: "SS_PERFORMANCE"}`. Instagram first shows it only to non-followers, then shares it to followers if it performs. Default: 3 of the 5 daily reels are trials and 2 are normal. Compare trials only against other trials, because they reach a different audience. Requires 1,000+ followers; if a trial post fails, repost it as a normal reel. Other platforms are unaffected.
   - **TikTok**: `privacyLevel: PUBLIC_TO_EVERYONE`, all disabled* false, `isBrandedContent: false`, `isYourBrand: false`, `isAiGenerated: true`, caption + `tags_tt`.
   - **YouTube**: `title: yt_title`, `privacyStatus: public`, `shouldNotifySubscribers: true`, `containsSyntheticMedia: true`, `isMadeForKids: false`, `playlistIds: [Devotionals]`. Description = caption without the comment CTA (the DM automation is Instagram-only).
   - **Threads / X**: `short`.
3. Keyword auto-DM (Instagram only): `blotato_create_automation` on account `49725`, `isActive: true`, triggers comment-received + message-received on the keyword (lowercase), `dmMessage: dm`, 3 custom `commentReply` variants using `{{mention}}`.

## Step 5 — Report

Give a table: slot · theme · hook · keyword · post IDs. Include credits used (Genrok balance via `get_account`) and any rejected or re-rendered clips.

## Guardrails

- Elizabeth is an AI host: always set the AI / synthetic flags (IG `isAiGenerated`, TikTok `isAiGenerated`, YouTube `containsSyntheticMedia`).
- No medical outcome claims. Health reels speak faith over fear and never tell anyone to skip treatment or promise a cure.
- No fabricated specifics that read as verifiable facts (employer names, dollar amounts, diagnoses). Time spans and emotions are fine.
- Scripture must be quoted or paraphrased accurately with the reference.
- TikTok has no keyword auto-DM. TikTok captions always send people to DM the keyword on Instagram (see CTA per platform), never "comment and I'll send".

## Cost

5 reels/day × 12 Genrok credits = **60 credits/day**. Check the Genrok balance before each batch.

**Fallback (approved by the user, 2026-12-12):** if Genrok can't cover every clip (balance under 12 × clips left, or a render fails for lack of credits), render the remaining clips on Higgsfield Grok Video 1.5 (`grok_video_v15`, 9:16, 720p, 8s, no audio, same face reference and prompt; about 64 Higgsfield credits per clip). Check the Higgsfield balance first; if it can't cover them either, stop and report. Always tell the user which clips used the fallback and what each service spent, and remind them to top up Genrok. This applies to every host (Elizabeth, Emily, the Exceedingly host).

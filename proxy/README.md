# Take It Captive answer proxy

A Cloudflare Worker that writes each answer, and each Storm mode storm, with
Claude. It holds the Claude API key as a secret, adds the system prompt
(English or Spanish, by the phone's language), limits each device to 20
requests a minute (answers and storms together), and stores and logs nothing.

## Deploy

From this `proxy` folder:

1. `npx wrangler deploy`
   (signs you in to Cloudflare the first time). It prints the Worker's
   address, like `https://takeitcaptive-proxy.<your-subdomain>.workers.dev`.
2. `npx wrangler secret put ANTHROPIC_API_KEY`
   and paste a Claude API key when asked.

## Point the app at it

In the repo, copy `Config/Secrets.example.xcconfig` to
`Config/Secrets.xcconfig` (if you haven't) and set:

```
CLAUDE_PROXY_URL = https:/$()/takeitcaptive-proxy.<your-subdomain>.workers.dev
```

Write the slashes as `/$()/` exactly as above, because `.xcconfig` files treat
`//` as a comment. Then rebuild the app. With no address set, the app answers
from its reviewed library on the device.

## What it sends and returns

The app sends `{thought, language, deviceID}` (deviceID is an anonymous random
id used only for the rate limit). The Worker returns
`{status:"ok", terrain, rebuke, declaration, reference}` or
`{status:"declined", message}`. Scripture text never comes from the model: the
app looks `reference` (for example `ISA 26:3`) up in its bundled Berean
Standard Bible or Reina-Valera 1909.

Model: `claude-haiku-4-5-20251001`, the same one SpeakLife uses.

## Storms (Storm mode)

The same address also writes storms. The app sends
`{type:"storm", storm, language, deviceID}`, where `storm` is what the player
named (1 to 300 characters) and `language` is `"en"` or `"es"`. A request with
no `type` (or `type:"answer"`) is an answer request and works exactly as
before.

The Worker asks Claude (its own 7.5 second timeout) for a storm name, a
category and 4 to 6 lie/declaration pairs, using the storm prompts in
`src/stormPrompts.ts`, and returns one of:

- `{status:"ok", storm_name, category, pairs:[{lie, verse_ref, declaration}]}`.
  `category` is one of `fear, health, finances, family, marriage, grief,
  shame, loneliness, identity`, or `null` if Claude gave something else.
  `storm_name` may be `""`; the app then uses the library storm's name.
  `verse_ref` is a USFM reference like `JER 30:17`, or `null` when Claude's
  was unreadable (the app drops that pair). Malformed pairs are dropped here;
  with fewer than 4 left the Worker returns `{status:"error"}` (502).
- `{status:"crisis"}` when the storm points to self-harm, suicide or abuse.
  The app shows its crisis screen, no game.
- `{status:"declined"}` for off-topic or abusive input. The app offers the
  library storms.

Errors use the same statuses as answers: 400 for a bad request, 429
`rate_limited`, 502 for a bad reply from Claude, 504 for a timeout. The storm
text, like a thought, is sent to Claude for that one request and never stored
or logged. The app checks every pair against the house rules again and looks
each verse up in its bundled Bible.

### Redeploy for Claude storms

The storm request type is new, so the Worker must be deployed again before
storms use Claude. From this `proxy` folder run:

```
npx wrangler deploy
```

The API key secret stays as it is. Until you redeploy, the deployed Worker
treats a storm request as an answer request with no thought and answers 400,
so the app's storm requests fail and every round plays a reviewed library
storm. Nothing breaks; storms just are not personal yet.

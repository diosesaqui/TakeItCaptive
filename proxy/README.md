# Take It Captive answer proxy

A Cloudflare Worker that writes each answer with Claude. It holds the Claude
API key as a secret, adds the system prompt (English or Spanish, by the
phone's language), limits each device to 20 answers a minute, and stores and
logs nothing.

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

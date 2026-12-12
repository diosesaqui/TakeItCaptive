# Claude answer proxy

A small Cloudflare Worker that lets Take It Captive ask Claude to choose an
answer on phones without Apple Intelligence, without an API key in the app.

The app calls it only after the on-device crisis screen has passed, and only
as the second provider in the chain (Foundation Models, then this, then the
curated library). The app gives up after 3 seconds and answers from the
curated library.

## What it does

`POST /` (any path) with

```json
{
  "thought": "I have a job interview tomorrow and I'm terrified",
  "candidates": [
    { "id": "fut-001", "topic": "fear_of_future", "declaration": "..." }
  ]
}
```

returns

```json
{ "topic": "fear_of_future", "pairID": "fut-001", "tailoredDeclaration": "... or null" }
```

- Sends only the thought and the candidates to the Claude Messages API.
  No verse text, no user id, no device data.
- Checks that `pairID` is one of the candidates and that `topic` is that
  candidate's topic; anything else is a 502 and the app falls back.
- Keeps a tailored declaration only when it is a short edit; the app checks
  again (`AnswerEngine.acceptedTailoring`).
- Stores nothing: no KV, D1 or R2 bindings, Workers observability off, and the
  code never logs the request body.

Errors: 400 bad request, 405 not POST, 413 too large, 429 rate limited,
502 no valid answer, 503 key not set, 504 Claude timed out.

## Deploy

```bash
cd server/claude-proxy
npm install
npx wrangler login
npx wrangler secret put ANTHROPIC_API_KEY   # paste the key; it never goes in a file
npx wrangler deploy
```

Then set `ClaudeProxyURL` in `TakeItCaptive/Resources/Info.plist` to the
deployed URL (for example `https://take-it-captive-claude-proxy.<account>.workers.dev/`).
An empty value turns the provider off.

## Open items

- TODO(launch): deploy before launch; until then the app answers on device
  and from the curated library only.
- TODO(launch): confirm the model id `claude-sonnet-5-5` and its latency at
  this prompt size (about 200 candidates). If it is too slow for 3 seconds,
  send only the top few topics' candidates from the app.
- TODO(abuse): add a Cloudflare rate-limiting rule (per IP) and, later,
  App Attest so only the app can call it. There is no shared secret on
  purpose: anything shipped in the app can be extracted.
- TODO(privacy): the App Privacy label must say thought text is sent to
  Anthropic for one answer and not stored by us. Check Anthropic's data
  retention terms for the account and note them in the privacy policy.

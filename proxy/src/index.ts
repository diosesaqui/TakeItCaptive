// Take It Captive answer proxy (Cloudflare Worker).
//
// The app POSTs {thought, language, deviceID}. The Worker adds the system
// prompt (SpeakLife's Take It Captive prompt, chosen by language), calls
// Claude, checks the reply's shape and returns
//   {status: "ok", terrain, rebuke, declaration, reference}
// or {status: "declined", message}.
//
// Privacy: the thought is sent to Claude for this one request and is never
// stored or logged here. The API key is a Worker secret (ANTHROPIC_API_KEY).
// Scripture never comes back: `reference` is a USFM reference ("ISA 26:3")
// that the app looks up in its bundled public-domain Bible.

import { SYSTEM_PROMPT_EN, SYSTEM_PROMPT_ES } from "./prompts";

interface RateLimiter {
  limit(options: { key: string }): Promise<{ success: boolean }>;
}

interface Env {
  ANTHROPIC_API_KEY: string;
  DEVICE_LIMITER?: RateLimiter;
}

// Same Claude Haiku model SpeakLife's Take It Captive uses.
const MODEL = "claude-haiku-4-5-20251001";
const ANTHROPIC_URL = "https://api.anthropic.com/v1/messages";
const CLAUDE_TIMEOUT_MS = 7500; // the app gives up at 8 s
const MAX_THOUGHT_LENGTH = 1000;

const TERRAINS = new Set([
  "fear", "condemnation", "lack", "rejection", "sickness",
  "inadequacy", "abandonment", "confusion", "lust",
]);

const BOOK_CODES = new Set(
  ("GEN EXO LEV NUM DEU JOS JDG RUT 1SA 2SA 1KI 2KI 1CH 2CH EZR NEH EST JOB PSA PRO ECC SNG ISA JER LAM " +
   "EZK DAN HOS JOL AMO OBA JON MIC NAM HAB ZEP HAG ZEC MAL MAT MRK LUK JHN ACT ROM 1CO 2CO GAL EPH PHP " +
   "COL 1TH 2TH 1TI 2TI TIT PHM HEB JAS 1PE 2PE 1JN 2JN 3JN JUD REV").split(" "),
);
const REFERENCE = /^([1-3]?[A-Z]{2,3}) (\d{1,3}):(\d{1,3})(?:-(\d{1,3}))?$/;

const DECLINED_MESSAGE = {
  en: "We won't write words against another person. Tell us what's underneath it, and we'll answer that.",
  es: "No escribimos palabras contra otra persona. Cuéntanos qué hay debajo de eso y lo respondemos.",
};

type Language = "en" | "es";

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json; charset=utf-8", "cache-control": "no-store" },
  });
}

function normalizeReference(raw: unknown): string | null {
  if (typeof raw !== "string") return null;
  const value = raw.trim().toUpperCase().replace(/\s+/g, " ").replace(/[–—]/g, "-");
  const match = REFERENCE.exec(value);
  if (!match || !BOOK_CODES.has(match[1])) return null;
  return value;
}

function extractJSON(text: string): Record<string, unknown> | null {
  const start = text.indexOf("{");
  const end = text.lastIndexOf("}");
  if (start < 0 || end <= start) return null;
  try {
    return JSON.parse(text.slice(start, end + 1));
  } catch {
    return null;
  }
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    if (request.method !== "POST") return json({ status: "error" }, 405);
    if (!env.ANTHROPIC_API_KEY) return json({ status: "error" }, 503);

    let body: { thought?: unknown; language?: unknown; deviceID?: unknown };
    try {
      body = await request.json();
    } catch {
      return json({ status: "error" }, 400);
    }

    const thought = typeof body.thought === "string" ? body.thought.trim() : "";
    if (!thought || thought.length > MAX_THOUGHT_LENGTH) return json({ status: "error" }, 400);
    const language: Language = body.language === "es" ? "es" : "en";
    const deviceID = typeof body.deviceID === "string" && body.deviceID.length <= 64 ? body.deviceID : "";

    // Per-device rate limit; fall back to the caller's IP when no id came.
    const limiterKey = deviceID || request.headers.get("cf-connecting-ip") || "anonymous";
    if (env.DEVICE_LIMITER) {
      const { success } = await env.DEVICE_LIMITER.limit({ key: limiterKey });
      if (!success) return json({ status: "rate_limited" }, 429);
    }

    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), CLAUDE_TIMEOUT_MS);
    let text: string;
    try {
      const upstream = await fetch(ANTHROPIC_URL, {
        method: "POST",
        signal: controller.signal,
        headers: {
          "content-type": "application/json",
          "x-api-key": env.ANTHROPIC_API_KEY,
          "anthropic-version": "2023-06-01",
        },
        body: JSON.stringify({
          model: MODEL,
          max_tokens: 400,
          system: language === "es" ? SYSTEM_PROMPT_ES : SYSTEM_PROMPT_EN,
          messages: [
            { role: "user", content: (language === "es" ? "El pensamiento: " : "The thought: ") + thought },
          ],
        }),
      });
      if (!upstream.ok) return json({ status: "error" }, 502);
      const data = (await upstream.json()) as { content?: Array<{ type: string; text?: string }> };
      text = data.content?.find((block) => block.type === "text")?.text ?? "";
    } catch {
      return json({ status: "error" }, 504);
    } finally {
      clearTimeout(timer);
    }

    const parsed = extractJSON(text);
    if (!parsed) return json({ status: "error" }, 502);

    // A decline stays a decline: the app shows a calm message, not an answer.
    if (parsed.terrain === "decline") {
      return json({ status: "declined", message: DECLINED_MESSAGE[language] });
    }

    const terrain = typeof parsed.terrain === "string" ? parsed.terrain.trim().toLowerCase() : "";
    const rebuke = typeof parsed.rebuke === "string" ? parsed.rebuke.trim() : "";
    const declaration = typeof parsed.declaration === "string" ? parsed.declaration.trim() : "";
    if (!TERRAINS.has(terrain) || !declaration) return json({ status: "error" }, 502);

    // The app checks the house rules and looks the reference up; an
    // unreadable reference comes back as null and the app uses a library verse.
    return json({
      status: "ok",
      terrain,
      rebuke,
      declaration,
      reference: normalizeReference(parsed.reference),
    });
  },
};

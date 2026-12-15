// Take It Captive proxy (Cloudflare Worker). Two request types, one endpoint.
//
// Answer (no `type`, or type "answer"): the app POSTs {thought, language,
// deviceID}. The Worker adds the system prompt (SpeakLife's Take It Captive
// prompt, chosen by language), calls Claude, checks the reply's shape and
// returns
//   {status: "ok", terrain, rebuke, declaration, reference}
// or {status: "declined", message}.
//
// Storm (type "storm", Storm mode): the app POSTs {type: "storm", storm,
// language, deviceID}. Claude writes the storm the player named and the
// Worker returns
//   {status: "ok", storm_name, category, pairs: [{lie, verse_ref, declaration}]}
// or {status: "crisis"} (the app shows its crisis screen) or
// {status: "declined"} (the app offers library storms).
//
// Privacy: the thought or storm text is sent to Claude for this one request
// and is never stored or logged here. The API key is a Worker secret
// (ANTHROPIC_API_KEY). Scripture never comes back: `reference` and
// `verse_ref` are USFM references ("ISA 26:3") that the app looks up in its
// bundled public-domain Bible.

import { SYSTEM_PROMPT_EN, SYSTEM_PROMPT_ES } from "./prompts";
import { STORM_CATEGORIES, STORM_PROMPT_EN, STORM_PROMPT_ES } from "./stormPrompts";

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
const ANSWER_MAX_TOKENS = 400;

const STORM_TIMEOUT_MS = 7500; // the app gives up at 8 s and plays a library storm
const MAX_STORM_LENGTH = 300;
const STORM_MAX_TOKENS = 900;
const MIN_STORM_PAIRS = 4;
const MAX_STORM_PAIRS = 6;
const MAX_STORM_NAME_LENGTH = 40;
const MAX_LIE_LENGTH = 200;
const MAX_DECLARATION_LENGTH = 300;

const TERRAINS = new Set([
  "fear", "condemnation", "lack", "rejection", "sickness",
  "inadequacy", "abandonment", "confusion", "lust",
]);

const STORM_CATEGORY_SET = new Set<string>(STORM_CATEGORIES);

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
type Body = Record<string, unknown>;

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

function trimmedString(value: unknown): string {
  return typeof value === "string" ? value.trim() : "";
}

function language(body: Body): Language {
  return body.language === "es" ? "es" : "en";
}

// "Whose voice is this?": the user sorted the thought before asking. Only
// these exact values are read; anything else writes as before, for a lie.
type Verdict = "god" | "mine" | "not_mine";

function verdict(body: Body): Verdict | null {
  const value = body.verdict;
  return value === "god" || value === "mine" || value === "not_mine" ? value : null;
}

// Added after the thought for God's voice and the user's own thought: no
// rebuke, and a declaration that agrees with it rather than fighting it.
const VERDICT_NOTE: Record<"god" | "mine", Record<Language, string>> = {
  god: {
    en: "\n\nThe person tested this thought and believes it is God's voice: true, life-giving, from the Shepherd. Do not treat it as a lie and do not rebuke it. Leave \"rebuke\" empty. Pick the terrain it touches, a reference that supports trusting and acting on it, and a first-person declaration of faith and obedience that agrees with it.",
    es: "\n\nLa persona probó este pensamiento y cree que es la voz de Dios: verdadero, que da vida, del Pastor. No lo trates como una mentira y no lo reprendas. Deja \"rebuke\" vacío. Elige el terreno que toca, una referencia que respalde confiar y actuar, y una declaración en primera persona de fe y obediencia que esté de acuerdo con él.",
  },
  mine: {
    en: "\n\nThe person tested this thought and says it is their own: a real feeling, worry or need, not an attack. Do not rebuke it or command it to leave. Leave \"rebuke\" empty. Pick the terrain it touches, a reference about bringing it to God, and a gentle, grace-based first-person declaration of trust.",
    es: "\n\nLa persona probó este pensamiento y dice que es suyo: un sentimiento, una preocupación o una necesidad real, no un ataque. No lo reprendas ni le ordenes que se vaya. Deja \"rebuke\" vacío. Elige el terreno que toca, una referencia sobre llevárselo a Dios, y una declaración de confianza en primera persona, llena de gracia.",
  },
};

function deviceID(body: Body): string {
  return typeof body.deviceID === "string" && body.deviceID.length <= 64 ? body.deviceID : "";
}

// Per-device rate limit, shared by both request types; falls back to the
// caller's IP when no id came. Returns a 429 response when over the limit.
async function rateLimit(request: Request, env: Env, device: string): Promise<Response | null> {
  if (!env.DEVICE_LIMITER) return null;
  const key = device || request.headers.get("cf-connecting-ip") || "anonymous";
  const { success } = await env.DEVICE_LIMITER.limit({ key });
  return success ? null : json({ status: "rate_limited" }, 429);
}

type ClaudeResult = { text: string } | { error: Response };

// One call to Claude with a system prompt and one user message. An upstream
// error maps to 502, a timeout or network failure to 504. Nothing is logged.
async function callClaude(
  env: Env,
  options: { system: string; user: string; maxTokens: number; timeoutMs: number },
): Promise<ClaudeResult> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), options.timeoutMs);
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
        max_tokens: options.maxTokens,
        system: options.system,
        messages: [{ role: "user", content: options.user }],
      }),
    });
    if (!upstream.ok) return { error: json({ status: "error" }, 502) };
    const data = (await upstream.json()) as { content?: Array<{ type: string; text?: string }> };
    return { text: data.content?.find((block) => block.type === "text")?.text ?? "" };
  } catch {
    return { error: json({ status: "error" }, 504) };
  } finally {
    clearTimeout(timer);
  }
}

// MARK: - Answer

async function handleAnswer(request: Request, env: Env, body: Body): Promise<Response> {
  const thought = trimmedString(body.thought);
  if (!thought || thought.length > MAX_THOUGHT_LENGTH) return json({ status: "error" }, 400);
  const lang = language(body);
  const sorted = verdict(body);
  const note = sorted === "god" || sorted === "mine" ? VERDICT_NOTE[sorted][lang] : "";

  const limited = await rateLimit(request, env, deviceID(body));
  if (limited) return limited;

  const result = await callClaude(env, {
    system: lang === "es" ? SYSTEM_PROMPT_ES : SYSTEM_PROMPT_EN,
    user: (lang === "es" ? "El pensamiento: " : "The thought: ") + thought + note,
    maxTokens: ANSWER_MAX_TOKENS,
    timeoutMs: CLAUDE_TIMEOUT_MS,
  });
  if ("error" in result) return result.error;

  const parsed = extractJSON(result.text);
  if (!parsed) return json({ status: "error" }, 502);

  // A decline stays a decline: the app shows a calm message, not an answer.
  if (parsed.terrain === "decline") {
    return json({ status: "declined", message: DECLINED_MESSAGE[lang] });
  }

  const terrain = trimmedString(parsed.terrain).toLowerCase();
  const rebuke = trimmedString(parsed.rebuke);
  const declaration = trimmedString(parsed.declaration);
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
}

// MARK: - Storm

interface StormPairOut {
  lie: string;
  verse_ref: string | null;
  declaration: string;
}

// Pairs with a usable lie and declaration, at most 6. A pair whose verse
// reference is unreadable is kept with verse_ref null: the app drops it.
function stormPairs(raw: unknown): StormPairOut[] {
  if (!Array.isArray(raw)) return [];
  const pairs: StormPairOut[] = [];
  for (const item of raw) {
    if (!item || typeof item !== "object") continue;
    const entry = item as Record<string, unknown>;
    const lie = trimmedString(entry.lie);
    const declaration = trimmedString(entry.declaration);
    if (!lie || lie.length > MAX_LIE_LENGTH) continue;
    if (!declaration || declaration.length > MAX_DECLARATION_LENGTH) continue;
    pairs.push({ lie, verse_ref: normalizeReference(entry.verse_ref), declaration });
    if (pairs.length === MAX_STORM_PAIRS) break;
  }
  return pairs;
}

async function handleStorm(request: Request, env: Env, body: Body): Promise<Response> {
  const storm = trimmedString(body.storm);
  if (!storm || storm.length > MAX_STORM_LENGTH) return json({ status: "error" }, 400);
  const lang = language(body);

  const limited = await rateLimit(request, env, deviceID(body));
  if (limited) return limited;

  const result = await callClaude(env, {
    system: lang === "es" ? STORM_PROMPT_ES : STORM_PROMPT_EN,
    user: (lang === "es" ? "La tormenta: " : "The storm: ") + storm,
    maxTokens: STORM_MAX_TOKENS,
    timeoutMs: STORM_TIMEOUT_MS,
  });
  if ("error" in result) return result.error;

  const parsed = extractJSON(result.text);
  if (!parsed) return json({ status: "error" }, 502);

  // Crisis wins over everything: the app shows its crisis screen, no game.
  if (parsed.crisis === true) return json({ status: "crisis" });
  if (parsed.refused === true) return json({ status: "declined" });

  const pairs = stormPairs(parsed.pairs);
  if (pairs.length < MIN_STORM_PAIRS) return json({ status: "error" }, 502);

  const name = trimmedString(parsed.storm_name).replace(/\s+/g, " ");
  const category = trimmedString(parsed.category).toLowerCase();

  // An empty name or a null category is fine: the app falls back to the
  // library storm's name and category. The app checks the house rules on
  // every pair and looks each verse up.
  return json({
    status: "ok",
    storm_name: name.length <= MAX_STORM_NAME_LENGTH ? name : "",
    category: STORM_CATEGORY_SET.has(category) ? category : null,
    pairs,
  });
}

// MARK: - Entry

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    if (request.method !== "POST") return json({ status: "error" }, 405);
    if (!env.ANTHROPIC_API_KEY) return json({ status: "error" }, 503);

    let body: Body;
    try {
      const parsed: unknown = await request.json();
      if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) return json({ status: "error" }, 400);
      body = parsed as Body;
    } catch {
      return json({ status: "error" }, 400);
    }

    if (body.type === undefined || body.type === "answer") return handleAnswer(request, env, body);
    if (body.type === "storm") return handleStorm(request, env, body);
    return json({ status: "error" }, 400);
  },
};

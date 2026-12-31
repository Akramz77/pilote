interface Env {
  GEMINI_API_KEY?: string;
}

const MODEL = "gemini-2.5-flash";
const MAX_BODY_BYTES = 4_000_000;
const MAX_TOKENS_CAP = 1500;

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": "Authorization, Content-Type",
};

function json(body: unknown, status = 200): Response {
  return Response.json(body, { status, headers: CORS_HEADERS });
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }
    const url = new URL(request.url);
    if (url.pathname === "/ping") {
      return json({ ok: true, configured: Boolean(env.GEMINI_API_KEY) });
    }
    if (url.pathname !== "/ai/chat" || request.method !== "POST") {
      return json({ error: "not_found" }, 404);
    }
    if (!env.GEMINI_API_KEY) {
      return json({ error: "not_configured" }, 503);
    }

    const raw = await request.text();
    if (raw.length > MAX_BODY_BYTES) {
      return json({ error: "payload_too_large" }, 413);
    }
    let parsed: unknown;
    try {
      parsed = JSON.parse(raw);
    } catch {
      return json({ error: "invalid_json" }, 400);
    }
    if (!isRecord(parsed) || !Array.isArray(parsed.messages)) {
      return json({ error: "invalid_body" }, 400);
    }
    const maxTokens = typeof parsed.max_tokens === "number" ? Math.min(parsed.max_tokens, MAX_TOKENS_CAP) : 900;
    const temperature = typeof parsed.temperature === "number" ? parsed.temperature : 0.2;

    try {
      const upstream = await fetch("https://generativelanguage.googleapis.com/v1beta/openai/chat/completions", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${env.GEMINI_API_KEY}`,
        },
        body: JSON.stringify({
          model: MODEL,
          messages: parsed.messages,
          max_tokens: maxTokens,
          temperature,
        }),
      });
      const text = await upstream.text();
      return new Response(text, {
        status: upstream.status,
        headers: { ...CORS_HEADERS, "Content-Type": "application/json" },
      });
    } catch (error) {
      const message = error instanceof Error ? error.message : "unknown";
      return json({ error: "upstream_failed", message }, 502);
    }
  },
} satisfies ExportedHandler<Env>;

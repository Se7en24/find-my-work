// push-dispatcher (slice 5b): sends the pending push notifications through Firebase Cloud Messaging.
// It never takes an id, a token or a text from the request. Everything comes from the database claim (app_private.push_claim_batch), which also
// renders the text (privacy rules live in SQL: app_private.push_text). Access: a shared secret in the Authorization header, compared in constant time.
// Environment (never in git): PUSH_FN_KEY, SUPABASE_DB_URL (set by the platform), FCM_SERVICE_ACCOUNT_JSON.
// FCM_API_BASE and FCM_TOKEN_URL are honoured ONLY when FMW_ENV=local (the loopback fake server of scripts/local/fake_fcm.js); a hosted function cannot be pointed elsewhere.
import postgres from "npm:postgres@3.4.5";

const LOCAL = Deno.env.get("FMW_ENV") === "local";
const FCM_API_BASE = (LOCAL && Deno.env.get("FCM_API_BASE")) || "https://fcm.googleapis.com";
const FCM_TOKEN_URL = (LOCAL && Deno.env.get("FCM_TOKEN_URL")) || "https://oauth2.googleapis.com/token";
const SEND_TIMEOUT_MS = 8000;
const TIME_BUDGET_MS = 45000;
const BATCH = 100;
const PARALLEL = 10;

const enc = new TextEncoder();
const unauthorized = () => new Response(null, { status: 401 });
const json = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });

// Constant-time comparison: both sides are hashed first (equal length, no length leak) and compared without an early exit.
async function secretMatches(given: string, expected: string): Promise<boolean> {
  const [a, b] = await Promise.all([crypto.subtle.digest("SHA-256", enc.encode(given)), crypto.subtle.digest("SHA-256", enc.encode(expected))]);
  const x = new Uint8Array(a), y = new Uint8Array(b);
  let diff = 0;
  for (let i = 0; i < x.length; i++) diff |= x[i] ^ y[i];
  return diff === 0;
}

async function authorised(req: Request): Promise<boolean> {
  const expected = Deno.env.get("PUSH_FN_KEY") ?? "";
  if (expected.length < 16) return false;                        // not configured: nobody gets in
  const h = req.headers.get("authorization") ?? "";
  const given = h.toLowerCase().startsWith("bearer ") ? h.slice(7).trim() : "";
  const ok = await secretMatches(given, expected);
  return ok && given.length > 0;
}

// ---------- Google OAuth for FCM (service account, JWT bearer) ----------
type Sa = { client_email: string; private_key: string; project_id: string };
let saCache: Sa | null = null;
function serviceAccount(): Sa {
  if (saCache) return saCache;
  const raw = Deno.env.get("FCM_SERVICE_ACCOUNT_JSON");
  if (!raw) throw new Error("fcm_not_configured");
  const sa = JSON.parse(raw);
  if (!sa.client_email || !sa.private_key || !sa.project_id) throw new Error("fcm_not_configured");
  saCache = sa;
  return sa;
}
const b64url = (buf: ArrayBuffer | Uint8Array) => btoa(String.fromCharCode(...new Uint8Array(buf))).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
async function signJwt(sa: Sa): Promise<string> {
  const pem = sa.private_key.replace(/-----[A-Z ]+-----/g, "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey("pkcs8", der, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
  const now = Math.floor(Date.now() / 1000);
  const head = b64url(enc.encode(JSON.stringify({ alg: "RS256", typ: "JWT" })));
  const body = b64url(enc.encode(JSON.stringify({ iss: sa.client_email, scope: "https://www.googleapis.com/auth/firebase.messaging", aud: FCM_TOKEN_URL, iat: now, exp: now + 3600 })));
  const sig = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, enc.encode(head + "." + body));
  return head + "." + body + "." + b64url(sig);
}
let tokenCache: { value: string; exp: number } | null = null;
async function accessToken(force = false): Promise<string> {
  if (!force && tokenCache && tokenCache.exp > Date.now() + 60000) return tokenCache.value;
  const sa = serviceAccount();
  const r = await fetch(FCM_TOKEN_URL, { method: "POST", headers: { "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: await signJwt(sa) }), signal: AbortSignal.timeout(SEND_TIMEOUT_MS) });
  if (!r.ok) throw new Error("fcm_auth");
  const j = await r.json();
  tokenCache = { value: j.access_token, exp: Date.now() + (Number(j.expires_in) || 3000) * 1000 };
  return tokenCache.value;
}

// ---------- one message to one token ----------
type Verdict = "ok" | "drop" | "retry" | "fail";
type Sent = { verdict: Verdict; code: string };
type Text = { title: string; body: string; channel: string; silent: boolean; tag: string; data: Record<string, string> };

async function sendOne(token: string, t: Text, retried = false): Promise<Sent> {
  const sa = serviceAccount();
  const message = {
    token,
    notification: { title: t.title, body: t.body },
    data: Object.fromEntries(Object.entries(t.data).map(([k, v]) => [k, String(v)])),
    android: { priority: t.silent ? "NORMAL" : "HIGH", notification: { channel_id: t.channel, tag: t.tag.slice(0, 64), visibility: "PRIVATE" } },
    apns: { headers: { "apns-collapse-id": t.tag.slice(0, 64) } },
  };
  let res: Response;
  try {
    res = await fetch(`${FCM_API_BASE}/v1/projects/${encodeURIComponent(sa.project_id)}/messages:send`, {
      method: "POST", headers: { "content-type": "application/json", authorization: "Bearer " + (await accessToken(retried)) },
      body: JSON.stringify({ message }), signal: AbortSignal.timeout(SEND_TIMEOUT_MS) });
  } catch (e) {
    const name = (e as Error)?.name ?? "";
    return { verdict: "retry", code: name === "TimeoutError" || name === "AbortError" ? "timeout" : (e as Error)?.message === "fcm_auth" ? "fcm_auth" : "network" };
  }
  const status = res.status;
  const text = await res.text().catch(() => "");
  if (status >= 200 && status < 300) return { verdict: "ok", code: "" };
  let errStatus = "";
  try { errStatus = JSON.parse(text)?.error?.status ?? ""; } catch { /* not json */ }
  if (status === 404 || status === 400 && errStatus === "INVALID_ARGUMENT" || status === 403 && errStatus === "SENDER_ID_MISMATCH") return { verdict: "drop", code: "unregistered" };
  if (status === 401 || status === 403) return retried ? { verdict: "retry", code: "fcm_auth" } : await sendOne(token, t, true);   // one fresh access token, then give up for now
  if (status === 429 || status >= 500) return { verdict: "retry", code: "fcm_" + status };
  return { verdict: "fail", code: "fcm_" + status };
}

type Item = { id: string; type: string; attempt: number; tokens: { token: string; show_details: boolean }[]; full: Text; hidden: Text };
type Totals = { claimed: number; sent: number; retry: number; failed: number; skipped: number; dropped: number };

async function handle(sql: ReturnType<typeof postgres>, it: Item, totals: Totals) {
  const results: Sent[] = [];
  for (const tk of it.tokens) {
    const r = await sendOne(tk.token, tk.show_details ? it.full : it.hidden);
    results.push(r);
    if (r.verdict === "drop") { await sql`select app_private.push_drop_token(${tk.token})`; totals.dropped++; }
  }
  let result: string, code = "";
  if (results.some((r) => r.verdict === "ok")) result = "sent";
  else if (results.some((r) => r.verdict === "retry")) { result = "retry"; code = results.find((r) => r.verdict === "retry")!.code; }
  else if (results.every((r) => r.verdict === "drop")) { result = "skipped"; code = "unregistered"; }
  else { result = "failed"; code = results.find((r) => r.verdict === "fail")?.code ?? "fcm_error"; }
  const [row] = await sql`select app_private.push_complete(${it.id}::uuid, ${result}, ${code || null}) as done`;
  if (row?.done) { if (result === "sent") totals.sent++; else if (result === "retry") totals.retry++; else if (result === "skipped") totals.skipped++; else totals.failed++; }
}

async function run(): Promise<Totals> {
  const url = Deno.env.get("SUPABASE_DB_URL");
  if (!url) throw new Error("db_not_configured");
  const sql = postgres(url, { max: 2, prepare: false, idle_timeout: 5, connect_timeout: 10 });
  const totals: Totals = { claimed: 0, sent: 0, retry: 0, failed: 0, skipped: 0, dropped: 0 };
  const t0 = Date.now();
  try {
    while (Date.now() - t0 < TIME_BUDGET_MS) {
      const [{ b }] = await sql`select app_private.push_claim_batch(${BATCH}) as b`;
      const items: Item[] = b ?? [];
      if (items.length === 0) break;
      totals.claimed += items.length;
      for (let i = 0; i < items.length; i += PARALLEL) await Promise.all(items.slice(i, i + PARALLEL).map((it) => handle(sql, it, totals)));
      if (items.length < BATCH) break;
    }
  } finally { await sql.end({ timeout: 5 }); }
  return totals;
}

Deno.serve(async (req: Request) => {
  if (!(await authorised(req))) return unauthorized();            // 401 with an empty body for: no secret, a wrong secret, an anon or user JWT
  if (req.method !== "POST") return json(405, { error: "method" });
  try {
    const totals = await run();
    console.log(JSON.stringify({ evt: "push_batch", ...totals }));
    return json(200, totals);
  } catch (e) {
    console.log(JSON.stringify({ evt: "push_error", code: (e as Error)?.message?.slice(0, 40) ?? "error" }));   // never the token, the text or a connection string
    return json(500, { error: "dispatch_failed" });
  }
});

// The part of the Strava connection that needs the client secret.
//
// It stores nothing and has no access to the database. It is public (no Supabase
// login needed) because Strava's redirect arrives without one. What protects it:
// a sign-in result only works together with the random "verifier" that never
// left the phone which started the sign-in.
//
//   GET  /strava/config    is Strava set up, and with which client id
//   GET  /strava/callback  Strava returns here after the runner says yes
//   POST /strava/token     sign-in result + verifier -> tokens
//   POST /strava/refresh   refresh token -> new tokens
//   POST /strava/revoke    disconnects the runner

const clientId = Deno.env.get("STRAVA_CLIENT_ID") ?? "";
const clientSecret = Deno.env.get("STRAVA_CLIENT_SECRET") ?? "";
const ready = clientId !== "" && clientSecret !== "";
const maxAgeMs = 10 * 60 * 1000;

const encoder = new TextEncoder();

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", "Cache-Control": "no-store" },
  });

const sha256 = async (text: string) =>
  new Uint8Array(await crypto.subtle.digest("SHA-256", encoder.encode(text)));

const hex = (bytes: Uint8Array) =>
  [...bytes].map((b) => b.toString(16).padStart(2, "0")).join("");

const toBase64Url = (bytes: Uint8Array) =>
  btoa(String.fromCharCode(...bytes)).replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");

const fromBase64Url = (text: string) =>
  Uint8Array.from(atob(text.replaceAll("-", "+").replaceAll("_", "/")), (c) => c.charCodeAt(0));

const sealingKey = async () =>
  crypto.subtle.importKey("raw", await sha256(`repsi-seal:${clientSecret}`), "AES-GCM", false, [
    "encrypt",
    "decrypt",
  ]);

async function seal(data: unknown) {
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const box = new Uint8Array(
    await crypto.subtle.encrypt({ name: "AES-GCM", iv }, await sealingKey(), encoder.encode(JSON.stringify(data))),
  );
  const all = new Uint8Array(iv.length + box.length);
  all.set(iv);
  all.set(box, iv.length);
  return toBase64Url(all);
}

async function unseal(text: string) {
  const all = fromBase64Url(text);
  const plain = await crypto.subtle.decrypt(
    { name: "AES-GCM", iv: all.slice(0, 12) },
    await sealingKey(),
    all.slice(12),
  );
  return JSON.parse(new TextDecoder().decode(plain));
}

async function askStrava(params: Record<string, string>) {
  const response = await fetch("https://www.strava.com/oauth/token", {
    method: "POST",
    body: new URLSearchParams({ client_id: clientId, client_secret: clientSecret, ...params }),
  });
  if (!response.ok) {
    await response.body?.cancel();
    return json({ error: "strava_refused" }, response.status >= 500 ? 502 : 400);
  }
  const t = await response.json();
  return json({
    access_token: t.access_token,
    refresh_token: t.refresh_token,
    expires_at: t.expires_at,
    name: t.athlete?.firstname ?? null,
  });
}

const backToApp = (params: Record<string, string>) =>
  new Response(null, {
    status: 302,
    headers: {
      Location: `repsirun://strava?${new URLSearchParams(params)}`,
      "Cache-Control": "no-store",
    },
  });

Deno.serve(async (request) => {
  const url = new URL(request.url);
  const route = `${request.method} ${url.pathname.split("/").pop()}`;

  if (route === "GET config") return json({ client_id: ready ? clientId : null });
  if (!ready) return json({ error: "not_set_up" }, 503);

  if (route === "GET callback") {
    const code = url.searchParams.get("code");
    const state = url.searchParams.get("state");
    if (!code || !state) return backToApp({ outcome: "denied" });
    const scope = url.searchParams.get("scope") ?? "";
    if (!scope.split(",").includes("activity:write")) return backToApp({ outcome: "no_upload" });
    return backToApp({ outcome: "ok", grant: await seal({ code, state, at: Date.now() }) });
  }

  if (request.method !== "POST") return json({ error: "not_found" }, 404);
  let body: Record<string, unknown>;
  try {
    body = await request.json();
  } catch {
    return json({ error: "bad_request" }, 400);
  }
  const text = (name: string) => (typeof body?.[name] === "string" ? (body[name] as string) : "");

  if (route === "POST token") {
    let grant: { code: string; state: string; at: number };
    try {
      grant = await unseal(text("grant"));
    } catch {
      return json({ error: "bad_grant" }, 400);
    }
    const matches = hex(await sha256(text("verifier"))) === grant.state;
    if (!matches || Date.now() - grant.at > maxAgeMs) return json({ error: "bad_grant" }, 400);
    return askStrava({ grant_type: "authorization_code", code: grant.code });
  }
  if (route === "POST refresh") {
    return askStrava({ grant_type: "refresh_token", refresh_token: text("refresh_token") });
  }
  if (route === "POST revoke") {
    const response = await fetch("https://www.strava.com/oauth/revoke", {
      method: "POST",
      headers: { Authorization: `Basic ${btoa(`${clientId}:${clientSecret}`)}` },
      body: new URLSearchParams({ token: text("refresh_token") }),
    });
    await response.body?.cancel();
    return json({ ok: response.ok }, response.ok ? 200 : 502);
  }
  return json({ error: "not_found" }, 404);
});

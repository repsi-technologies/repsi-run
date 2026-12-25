// Runs the Supabase function "strava" against a fake Strava.
// node --experimental-strip-types tool/strava_function_test.mjs
import assert from "node:assert/strict";
import { createHash } from "node:crypto";

let handler;
const sent = [];
globalThis.Deno = {
  env: { get: (name) => ({ STRAVA_CLIENT_ID: "123", STRAVA_CLIENT_SECRET: "hush" })[name] },
  serve: (h) => (handler = h),
};
globalThis.fetch = async (url, init) => {
  sent.push([url, Object.fromEntries(init.body), init.headers]);
  return Response.json({
    access_token: "a", refresh_token: "r", expires_at: 1, athlete: { firstname: "Asha", id: 9 },
  });
};
await import("../supabase/functions/strava/index.ts");

const base = "https://x.supabase.co/strava";
const get = (path) => handler(new Request(`${base}/${path}`));
const post = (path, body) =>
  handler(new Request(`${base}/${path}`, { method: "POST", body: JSON.stringify(body) }));

assert.deepEqual(await (await get("config")).json(), { client_id: "123" });

const verifier = "secret-on-the-phone";
const state = createHash("sha256").update(verifier).digest("hex");
const back = await get(`callback?code=CODE42&state=${state}&scope=read,activity:write`);
assert.equal(back.status, 302);
const link = new URL(back.headers.get("location"));
assert.equal(link.protocol + link.host, "repsirun:strava");
assert.equal(link.searchParams.get("outcome"), "ok");
const grant = link.searchParams.get("grant");
assert.ok(!link.href.includes("CODE42"));

assert.equal((await post("token", { grant, verifier: "someone else" })).status, 400);
assert.equal((await post("token", { grant: grant.slice(0, -4) + "AAAA", verifier })).status, 400);
assert.equal((await post("token", { grant: "", verifier })).status, 400);
assert.equal(sent.length, 0);

const tokens = await (await post("token", { grant, verifier })).json();
assert.deepEqual(tokens, { access_token: "a", refresh_token: "r", expires_at: 1, name: "Asha" });
assert.equal(sent[0][1].code, "CODE42");
assert.equal(sent[0][1].client_secret, "hush");

await post("refresh", { refresh_token: "r" });
assert.deepEqual(sent[1][1], {
  client_id: "123", client_secret: "hush", grant_type: "refresh_token", refresh_token: "r",
});
assert.equal((await post("revoke", { refresh_token: "r" })).status, 200);
assert.equal(sent[2][2].Authorization, `Basic ${btoa("123:hush")}`);

const outcome = async (query) =>
  new URL((await get(`callback?${query}`)).headers.get("location")).searchParams.get("outcome");
assert.equal(await outcome("error=access_denied&state=1"), "denied");
assert.equal(await outcome("code=1&state=1&scope=read"), "no_upload");
assert.equal((await post("elsewhere", {})).status, 404);
console.log("strava function: all checks passed");

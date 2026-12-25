// The four calls. Nothing here writes a log line, and nothing may.
import { upTo } from "./body.ts";
import { base64url, fromBase64, wake } from "./apple.ts";
import { clockSlack, largestRequest, mostPasses, noteLength, noteLife, noteLifeStep, notesADay, notesAtOnce } from "./limits.ts";
import type { Context, Env, World } from "./platform.ts";

interface Box {
  key: string;
  alert: string | null;
  widget: string | null;
}

type Fields = Record<string, unknown>;

export class Refusal extends Error {
  status: number;
  code: string;
  extra: Fields;
  constructor(status: number, code: string, extra: Fields = {}) {
    super(code);
    this.status = status;
    this.code = code;
    this.extra = extra;
  }
}

const notANote = () => new Refusal(400, "notANote");
const refused = () => new Refusal(403, "refused");
const boxGone = () => new Refusal(404, "boxGone");

const boxNumber = /^[A-Za-z0-9_-]{22}$/;
const thirtyTwoBytes = /^[A-Za-z0-9_-]{43}$/;
const deviceToken = /^[0-9a-f]{16,200}$/;

function text(value: unknown, shape: RegExp): string {
  if (typeof value !== "string" || !shape.test(value)) throw notANote();
  return value;
}

const sha256 = async (data: string | Uint8Array<ArrayBuffer>) =>
  new Uint8Array(await crypto.subtle.digest("SHA-256", typeof data === "string" ? new TextEncoder().encode(data) : data));
const hashed = async (data: string | Uint8Array<ArrayBuffer>) => base64url(await sha256(data));

/** A box's number comes from its owner's key, so nobody with another key can ever open it. */
export const numberOf = async (key: string) => base64url((await sha256(fromBase64(key))).slice(0, 16));

export async function handle(request: Request, env: Env, context: Context, world: World): Promise<Response> {
  if (request.method !== "POST") return new Response(null, { status: 404 });
  const path = new URL(request.url).pathname;
  const call = { "/open": open, "/leave": leave, "/collect": collect, "/close": close }[path];
  if (!call) return new Response(null, { status: 404 });
  const body = await upTo(request, largestRequest);
  if (body === null) throw notANote();
  let fields: Fields;
  try {
    fields = JSON.parse(body);
    if (typeof fields !== "object" || fields === null) throw notANote();
  } catch {
    throw notANote();
  }
  return call({ fields, path, body, signature: request.headers.get("signature"), env, context, world });
}

interface Call {
  fields: Fields;
  path: string;
  body: string;
  signature: string | null;
  env: Env;
  context: Context;
  world: World;
}

/** The owner signs the path and the body, so a signature for one call is no use for another. */
async function signedBy(key: string, call: Call): Promise<void> {
  const stamp = call.fields.stamp;
  if (typeof stamp !== "number") throw refused();
  let valid = false;
  try {
    const verifier = await crypto.subtle.importKey("raw", fromBase64(key), { name: "Ed25519" }, false, ["verify"]);
    valid = await crypto.subtle.verify(
      { name: "Ed25519" },
      verifier,
      fromBase64(call.signature ?? ""),
      new TextEncoder().encode(`${call.path}\n${call.body}`),
    );
  } catch {
    valid = false;
  }
  if (!valid) throw refused();
  const now = call.world.now();
  if (Math.abs(now - stamp) > clockSlack) throw new Refusal(401, "stale", { now });
}

const find = (env: Env, number: string) =>
  env.DB.prepare("SELECT key, alert, widget FROM boxes WHERE number = ?").bind(number).first<Box>();

const week = (now: number) => Math.floor(now / 86400 / 7);

const isClosed = async (env: Env, number: string) =>
  !!(await env.DB.prepare("SELECT 1 AS yes FROM closed WHERE hash = ?").bind(await hashed(number)).first());

/**
 * Makes a box, or says something new about one: where to deliver, and which passes may write to it.
 * What's left out stays as it was. The version has to be higher than any heard before, so a late copy
 * of an earlier call, or a second phone that's behind, changes nothing.
 */
async function open(call: Call): Promise<Response> {
  const { fields, env, world } = call;
  const number = text(fields.box, boxNumber);
  const key = text(fields.key, thirtyTwoBytes);
  const alert = fields.alert == null ? null : text(fields.alert, deviceToken);
  const widget = fields.widget == null ? null : text(fields.widget, deviceToken);
  const version = fields.version;
  if (typeof version !== "number" || !Number.isSafeInteger(version) || version < 1) throw notANote();
  let passes: string | null = null;
  if (fields.passes != null) {
    if (!Array.isArray(fields.passes) || fields.passes.length > mostPasses) throw notANote();
    passes = JSON.stringify([...new Set(fields.passes.map((pass) => text(pass, thirtyTwoBytes)))]);
  }

  const old = await find(env, number);
  if ((await numberOf(key)) !== number || (old && old.key !== key)) throw refused();
  await signedBy(key, call);

  const closed = await hashed(number);
  const [made] = await env.DB.batch([
    // A new box has to say its passes. One that isn't new keeps what a call leaves out.
    env.DB.prepare(
      `INSERT INTO boxes (number, key, alert, widget, passes, version, week)
       SELECT ?, ?, ?, ?, COALESCE(?, '[]'), ?, ?
       WHERE NOT EXISTS (SELECT 1 FROM closed WHERE hash = ?)
         AND (? IS NOT NULL OR EXISTS (SELECT 1 FROM boxes WHERE number = ?))
       ON CONFLICT (number) DO UPDATE SET
         alert = COALESCE(excluded.alert, boxes.alert), widget = COALESCE(excluded.widget, boxes.widget),
         passes = COALESCE(?, boxes.passes), version = excluded.version, week = excluded.week
       WHERE excluded.version > boxes.version
       RETURNING 1 AS yes`,
    ).bind(number, key, alert, widget, passes, version, week(world.now()), closed, passes, number, passes),
    env.DB.prepare(
      `DELETE FROM counts WHERE box = ?
       AND pass NOT IN (SELECT value FROM boxes, json_each(boxes.passes) WHERE number = ?)`,
    ).bind(number, number),
  ]);
  if (!made!.results.length) {
    if (await isClosed(env, number)) throw new Refusal(410, "closed");
    const now = await env.DB.prepare("SELECT alert, widget, passes, version FROM boxes WHERE number = ?")
      .bind(number)
      .first<Box & { passes: string; version: number }>();
    if (!now) throw boxGone();
    // The same words again, from a phone that lost the answer: nothing to change, and nothing wrong.
    const said = [alert ?? now.alert, widget ?? now.widget, passes ?? now.passes];
    const same = now.version === version && String(said) === String([now.alert, now.widget, now.passes]);
    if (!same) throw new Refusal(409, "old");
  }
  return new Response(null, { status: 204 });
}

const holdsPass = "EXISTS (SELECT 1 FROM boxes, json_each(boxes.passes) WHERE number = ? AND value = ?)";

/**
 * Takes a note for a box. The caller gives no box of its own and signs nothing. No answer depends on
 * whether the owner is asleep, awake or has just collected, so none says anything about them.
 */
async function leave({ fields, env, context, world }: Call): Promise<Response> {
  const number = text(fields.box, boxNumber);
  const pass = text(fields.pass, thirtyTwoBytes);
  const note = text(fields.note, /^[A-Za-z0-9+/]+={0,2}$/);
  // Only the one way of writing those bytes: it's handed on as it came, to a phone that's strict.
  let bytes: Uint8Array<ArrayBuffer>;
  try {
    bytes = fromBase64(note);
    if (btoa(atob(note)) !== note) throw notANote();
  } catch {
    throw notANote();
  }
  if (bytes.length !== noteLength || typeof fields.shows !== "boolean") throw notANote();

  const box = await find(env, number);
  if (!box) throw boxGone();
  const hash = await hashed(pass);
  const allowed = async () => !!(await env.DB.prepare(`SELECT 1 AS yes WHERE ${holdsPass}`).bind(number, hash).first());
  if (!(await allowed())) throw refused();

  const named = await hashed(bytes);
  const before = async () =>
    !!(await env.DB.prepare("SELECT 1 AS yes FROM sent WHERE box = ? AND hash = ?").bind(number, named).first());
  const done = new Response(null, { status: 204 });
  // The same bytes again is a phone trying again after losing the answer. Collected or not.
  if (await before()) return done;

  const now = world.now();
  const counted = await env.DB.prepare(
    `INSERT INTO counts (box, pass, day, n) SELECT ?, ?, ?, 1 WHERE ${holdsPass}
     ON CONFLICT (box, pass, day) DO UPDATE SET n = n + 1 WHERE n < ?
     RETURNING n`,
  )
    .bind(number, hash, Math.floor(now / 86400), number, hash, notesADay)
    .first();
  if (!counted) {
    if (await before()) return done;
    if (!(await find(env, number))) throw boxGone();
    throw (await allowed()) ? new Refusal(429, "tooMany") : refused();
  }

  const expires = Math.floor((now + noteLife) / noteLifeStep) * noteLifeStep;
  // Both together, and only with the pass still good: the box may have closed since the first look.
  const [kept] = await env.DB.batch([
    env.DB.prepare(
      `INSERT INTO notes (box, hash, note, seq, expires)
       SELECT ?, ?, ?, COALESCE((SELECT MAX(seq) FROM notes WHERE box = ?), 0) + 1, ?
       WHERE ${holdsPass} AND NOT EXISTS (SELECT 1 FROM sent WHERE box = ? AND hash = ?)
       RETURNING 1 AS yes`,
    ).bind(number, named, note, number, expires, number, hash, number, named),
    env.DB.prepare(
      `INSERT INTO sent (box, hash, expires) SELECT ?, ?, ? WHERE ${holdsPass} ON CONFLICT DO NOTHING`,
    ).bind(number, named, expires, number, hash),
  ]);
  // After the answer, so how long Apple takes says nothing to the sender.
  if (kept!.results.length) context.waitUntil(deliver(env, world, number, box, fields.shows, note, named, expires));
  else if (!(await before())) throw (await find(env, number)) ? refused() : boxGone();
  return done;
}

async function deliver(
  env: Env, world: World, number: string, box: Box, shows: boolean, note: string, named: string, expires: number,
) {
  try {
    if ((await wake(env, world, box, shows, note, named, expires)) === "gone") {
      const column = shows ? "alert" : "widget";
      await env.DB.prepare(`UPDATE boxes SET ${column} = NULL WHERE number = ?`).bind(number).run();
    }
  } catch {
    // The note waits to be collected. An error would name an address, so none is logged.
  }
}

/**
 * Erases the notes the owner says it has saved, then hands over what's waiting without erasing it: an
 * answer lost on the way loses nothing. A note nobody says they have ends by itself within 48 hours.
 */
async function collect(call: Call): Promise<Response> {
  const { fields, env, world } = call;
  const number = text(fields.box, boxNumber);
  if (!Array.isArray(fields.have) || fields.have.length > notesAtOnce) throw notANote();
  const have = fields.have.map((hash) => text(hash, thirtyTwoBytes));
  const box = await find(env, number);
  if (!box) throw boxGone();
  await signedBy(box.key, call);
  const now = world.now();
  await env.DB.prepare("UPDATE boxes SET week = ? WHERE number = ? AND week <> ?").bind(week(now), number, week(now)).run();
  if (have.length) {
    const marks = have.map(() => "?").join(",");
    await env.DB.prepare(`DELETE FROM notes WHERE box = ? AND hash IN (${marks})`).bind(number, ...have).run();
  }
  const waiting = await env.DB.prepare("SELECT note FROM notes WHERE box = ? AND expires > ? ORDER BY seq LIMIT ?")
    .bind(number, now, notesAtOnce)
    .all<{ note: string }>();
  return Response.json({ notes: waiting.results.map((row) => row.note) });
}

async function close(call: Call): Promise<Response> {
  const { fields, env, world } = call;
  const number = text(fields.box, boxNumber);
  const box = await find(env, number);
  // A box that was never heard of is closed too, if its owner says so: an open may still be on its way.
  const key = box?.key ?? (fields.key == null ? null : text(fields.key, thirtyTwoBytes));
  if (key) {
    if (!box && (await numberOf(key)) !== number) throw refused();
    await signedBy(key, call);
    await env.DB.batch([
      ...erase(env, number),
      env.DB.prepare("INSERT INTO closed (hash, week) VALUES (?, ?) ON CONFLICT DO NOTHING").bind(
        await hashed(number),
        week(world.now()),
      ),
    ]);
  }
  return new Response(null, { status: 204 });
}

export const erase = (env: Env, number: string) =>
  ["notes", "sent", "counts"]
    .map((table) => env.DB.prepare(`DELETE FROM ${table} WHERE box = ?`).bind(number))
    .concat(env.DB.prepare("DELETE FROM boxes WHERE number = ?").bind(number));

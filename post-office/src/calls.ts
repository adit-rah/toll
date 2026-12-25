// The four calls. Nothing here writes a log line, and nothing may.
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

const boxNumber = /^[A-Za-z0-9_-]{22}$/; // 16 random bytes, chosen by the phone
const thirtyTwoBytes = /^[A-Za-z0-9_-]{43}$/;
const deviceToken = /^[0-9a-f]{16,200}$/;

function text(value: unknown, shape: RegExp): string {
  if (typeof value !== "string" || !shape.test(value)) throw notANote();
  return value;
}

export async function handle(request: Request, env: Env, context: Context, world: World): Promise<Response> {
  if (request.method !== "POST") return new Response(null, { status: 404 });
  const path = new URL(request.url).pathname;
  const call = { "/open": open, "/leave": leave, "/collect": collect, "/close": close }[path];
  if (!call) return new Response(null, { status: 404 });
  // Read no further than a request can honestly be.
  if (Number(request.headers.get("content-length") ?? 0) > largestRequest) throw notANote();
  const body = await request.text();
  if (body.length > largestRequest) throw notANote();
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

/**
 * Makes a box, or says again everything about one that's there: where to deliver and which passes may
 * write to it. A pass left out is cancelled. Saying it all each time means a lost call harms nothing.
 */
async function open(call: Call): Promise<Response> {
  const { fields, env, world } = call;
  const number = text(fields.box, boxNumber);
  const key = text(fields.key, thirtyTwoBytes);
  const alert = fields.alert == null ? null : text(fields.alert, deviceToken);
  const widget = fields.widget == null ? null : text(fields.widget, deviceToken);
  if (!Array.isArray(fields.passes) || fields.passes.length > mostPasses) throw notANote();
  const passes = [...new Set(fields.passes.map((pass) => text(pass, thirtyTwoBytes)))];

  const old = await find(env, number);
  if (old && old.key !== key) throw refused();
  await signedBy(key, call);

  const held = passes.map(() => "?").join(",");
  await env.DB.batch([
    env.DB.prepare(
      `INSERT INTO boxes (number, key, alert, widget, week) VALUES (?, ?, ?, ?, ?)
       ON CONFLICT (number) DO UPDATE SET alert = excluded.alert, widget = excluded.widget, week = excluded.week
       WHERE boxes.key = excluded.key`,
    ).bind(number, key, alert, widget, week(world.now())),
    env.DB.prepare("DELETE FROM passes WHERE box = ?").bind(number),
    ...passes.map((pass) => env.DB.prepare("INSERT INTO passes (box, pass) VALUES (?, ?)").bind(number, pass)),
    env.DB.prepare(`DELETE FROM counts WHERE box = ? ${held && `AND pass NOT IN (${held})`}`).bind(number, ...passes),
  ]);
  return new Response(null, { status: 204 });
}

/**
 * Takes a note for a box. The caller gives no box of its own and signs nothing. The answer is the same
 * whether the owner is asleep, awake or has just collected, so it says nothing about them.
 */
async function leave({ fields, env, context, world }: Call): Promise<Response> {
  const number = text(fields.box, boxNumber);
  const pass = text(fields.pass, thirtyTwoBytes);
  const note = text(fields.note, /^[A-Za-z0-9+/]+={0,2}$/);
  let bytes: Uint8Array<ArrayBuffer>;
  try {
    bytes = fromBase64(note);
  } catch {
    throw notANote();
  }
  if (bytes.length !== noteLength || typeof fields.shows !== "boolean") throw notANote();

  const box = await find(env, number);
  if (!box) throw new Refusal(404, "boxGone");
  const hash = await sha256(new TextEncoder().encode(pass));
  const allowed = await env.DB.prepare("SELECT 1 AS yes FROM passes WHERE box = ? AND pass = ?").bind(number, hash).first();
  if (!allowed) throw refused();

  // The same bytes twice is a phone trying again after losing our answer.
  const named = await sha256(bytes);
  const waiting = await env.DB.prepare("SELECT 1 AS yes FROM notes WHERE box = ? AND hash = ?").bind(number, named).first();
  if (waiting) return new Response(null, { status: 204 });

  const now = world.now();
  const counted = await env.DB.prepare(
    `INSERT INTO counts (box, pass, day, n) VALUES (?, ?, ?, 1)
     ON CONFLICT (box, pass, day) DO UPDATE SET n = n + 1 WHERE n < ?
     RETURNING n`,
  )
    .bind(number, hash, Math.floor(now / 86400), notesADay)
    .first();
  if (!counted) throw new Refusal(429, "tooMany");

  const expires = Math.floor((now + noteLife) / noteLifeStep) * noteLifeStep;
  await env.DB.prepare(
    `INSERT INTO notes (box, note, hash, expires) SELECT ?, ?, ?, ? WHERE EXISTS (SELECT 1 FROM boxes WHERE number = ?)
     ON CONFLICT DO NOTHING`,
  )
    .bind(number, note, named, expires, number)
    .run();

  // After the answer, so how long Apple takes says nothing to the sender.
  context.waitUntil(deliver(env, world, number, box, fields.shows, note, expires));
  return new Response(null, { status: 204 });
}

async function deliver(env: Env, world: World, number: string, box: Box, shows: boolean, note: string, expires: number) {
  try {
    if ((await wake(env, world, box, shows, note, expires)) === "gone") {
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
  if (!box) throw new Refusal(404, "boxGone");
  await signedBy(box.key, call);
  const now = world.now();
  await env.DB.prepare("UPDATE boxes SET week = ? WHERE number = ? AND week <> ?").bind(week(now), number, week(now)).run();
  if (have.length) {
    const marks = have.map(() => "?").join(",");
    await env.DB.prepare(`DELETE FROM notes WHERE box = ? AND hash IN (${marks})`).bind(number, ...have).run();
  }
  const waiting = await env.DB.prepare("SELECT note FROM notes WHERE box = ? AND expires > ? ORDER BY rowid LIMIT ?")
    .bind(number, now, notesAtOnce)
    .all<{ note: string }>();
  return Response.json({ notes: waiting.results.map((row) => row.note) });
}

const sha256 = async (data: Uint8Array<ArrayBuffer>) =>
  base64url(new Uint8Array(await crypto.subtle.digest("SHA-256", data)));

async function close(call: Call): Promise<Response> {
  const { fields, env } = call;
  const number = text(fields.box, boxNumber);
  const box = await find(env, number);
  // Closing a box that isn't there is done already.
  if (box) {
    await signedBy(box.key, call);
    await env.DB.batch(erase(env, number));
  }
  return new Response(null, { status: 204 });
}

export const erase = (env: Env, number: string) =>
  ["DELETE FROM notes WHERE box = ?", "DELETE FROM counts WHERE box = ?", "DELETE FROM passes WHERE box = ?", "DELETE FROM boxes WHERE number = ?"].map(
    (sql) => env.DB.prepare(sql).bind(number),
  );

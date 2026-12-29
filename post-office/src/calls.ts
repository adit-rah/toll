// The four calls. Nothing here writes a log line, and nothing may.
import { upTo } from "./body.ts";
import { fromBase64, wake } from "./apple.ts";
import { dailyMoment, pushesAMinute, heldLife, clockSlack, largestRequest, noteLength, noteLife, noteLifeStep, notesADay, notesAnHour, notesAtOnce } from "./limits.ts";
import { mayTake, turnedAway } from "./meter.ts";
import type { Context, Env, World } from "./platform.ts";
import { Refusal, said, notANote, refused, boxGone, boxNumber, thirtyTwoBytes, text, hashed, numberOf, signedBy, find, week, heldHere, type Box, type Fields, type Call } from "./call.ts";
import { open } from "./open.ts";
import { erase } from "./sweep.ts";
export { Refusal, numberOf } from "./call.ts";

export async function handle(request: Request, env: Env, context: Context, world: World): Promise<Response> {
  if (request.method !== "POST") return new Response(null, { status: 404 });
  const path = new URL(request.url).pathname;
  const call = { "/open": open, "/leave": leave, "/collect": collect, "/close": close }[path];
  if (!call) return new Response(null, { status: 404 });
  // Before the call is even read. It names no box, so a phone takes it as not reached and asks later.
  if (!(await mayTake(env, world.now()))) return new Response(null, { status: 429 });
  try {
    const response = await answer(call, path, request, env, context, world);
    if (!response.ok) context.waitUntil(turnedAway(env, world.now()).catch(() => {}));
    return response;
  } catch (error) {
    context.waitUntil(turnedAway(env, world.now()).catch(() => {}));
    throw error;
  }
}

async function answer(
  call: (call: Call) => Promise<Response>, path: string, request: Request, env: Env, context: Context, world: World,
): Promise<Response> {
  const body = await upTo(request, largestRequest);
  if (body === null) throw notANote();
  let fields: Fields;
  try {
    fields = JSON.parse(body);
    if (typeof fields !== "object" || fields === null) throw notANote();
  } catch {
    throw notANote();
  }
  try {
    return await call({ fields, path, body, request, env, context, world });
  } catch (error) {
    if (error instanceof Refusal && typeof fields.box === "string" && boxNumber.test(fields.box)) error.box = fields.box;
    throw error;
  }
}

// A waiting link's pass stops on its own day, whether or not the owner's phone is ever opened again.
const holdsPass = (today: number) => `EXISTS (SELECT 1 FROM boxes, json_each(boxes.passes) AS held
  WHERE number = ? AND held.value = ? AND NOT EXISTS
    (SELECT 1 FROM json_each(boxes.until) AS link WHERE link.key = held.value AND link.value <= ${today}))`;

/**
 * Takes a note for a box. The caller gives no box of its own and signs nothing. A note that's well
 * made is always answered the same: kept, refused by a cancelled pass, over the limit, or for a box
 * that's gone. So no answer says anything about the owner, not even that they removed the sender.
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
  // Held until a time the sender's phone names, on a whole minute. Nothing here ever says it back, to
  // the reader or to a sender.
  const held = fields.held ?? false;
  if (typeof held !== "boolean") throw notANote();

  // Every well-made note takes the same trips to the database, kept or not, so the time the answer
  // takes says as little as the answer.
  const box = await find(env, number);
  const hash = await hashed(pass);
  const named = await hashed(bytes);
  const now = world.now();
  let ready = 0;
  if (held) {
    let at = fields.at;
    if (typeof at !== "number" || !Number.isInteger(at)) throw notANote();
    // Its moment passed on the way: the next one, so it's never given out as it arrives.
    if (at <= now && at % 86400 === dailyMoment) at += 86400;
    // A time that can't be taken says what time it is, and the phone keeps the note and asks again.
    if (at % 60 !== 0 || at > now + 25 * 3600 + clockSlack) throw new Refusal(401, "stale", { now });
    ready = at;
  }
  const hour = Math.floor(now / 3600);
  const holds = holdsPass(Math.floor(now / 86400));
  // Rolling, so neither limit starts afresh at midnight: this hour and the last, and the last 24.
  const since = "(SELECT COALESCE(SUM(n), 0) FROM counts WHERE box = ? AND pass = ? AND hour >= ?)";
  // The same bytes again is a phone trying again after losing the answer. Collected or not.
  const counted = await env.DB.prepare(
    `INSERT INTO counts (box, pass, hour, n) SELECT ?, ?, ?, 1
     WHERE ${holds} AND NOT EXISTS (SELECT 1 FROM sent WHERE box = ? AND hash = ?)
       AND ${since} < ? AND ${since} < ?
     ON CONFLICT (box, pass, hour) DO UPDATE SET n = n + 1
     RETURNING n`,
  )
    .bind(number, hash, hour, number, hash, number, named, number, hash, hour - 1, notesAnHour,
      number, hash, hour - 24, notesADay)
    .first();

  const life = held ? heldLife : noteLife;
  const expires = Math.floor((Math.max(now, ready) + life) / noteLifeStep) * noteLifeStep;
  // What it will push when it's given out, the same for every held note.
  const push = held ? (fields.shows ? 1 : 0) : null;
  const within = counted ? 1 : 0;
  // Both together, and only with the pass still good: the box may have closed since the first look.
  const [kept] = await env.DB.batch([
    env.DB.prepare(
      `INSERT INTO notes (box, hash, note, seq, expires, ready, push)
       SELECT ?, ?, ?, IIF(?, 0, COALESCE((SELECT MAX(seq) FROM notes WHERE box = ?), 0) + 1), ?, ?, ?
       WHERE ? AND ${holds} AND NOT EXISTS (SELECT 1 FROM sent WHERE box = ? AND hash = ?)
       RETURNING 1 AS yes`,
    ).bind(number, named, note, held ? 1 : 0, number, expires, ready, push, within, number, hash, number, named),
    env.DB.prepare(
      `INSERT INTO sent (box, hash, expires) SELECT ?, ?, ? WHERE ? AND ${holds} ON CONFLICT DO NOTHING`,
    ).bind(number, named, expires, within, number, hash),
  ]);
  // After the answer, so how long Apple takes says nothing to the sender.
  // A held note pushes nothing now, which would tell the hour it came.
  if (box && !held && kept!.results.length) {
    context.waitUntil(deliver(env, world, number, box, fields.shows, note, named, expires));
  }
  return said(number, "ok");
}

/** Pushes for the held notes whose time has come, as if each had just arrived. Run every minute. */
export async function wakeDue(env: Env, context: Context, world: World): Promise<void> {
  const due = await env.DB.prepare(
    "SELECT box, hash, note, expires, push FROM notes WHERE push IS NOT NULL AND ready <= ? LIMIT ?",
  )
    .bind(world.now(), pushesAMinute)
    .all<{ box: string; hash: string; note: string; expires: number; push: number }>();
  for (const row of due.results) {
    // Claimed in one statement, so a run that overlaps the last one pushes nothing twice.
    const claimed = await env.DB.prepare(
      "UPDATE notes SET push = NULL WHERE box = ? AND hash = ? AND push IS NOT NULL RETURNING 1 AS yes",
    ).bind(row.box, row.hash).first();
    if (!claimed) continue;
    const box = await find(env, row.box);
    if (box) context.waitUntil(deliver(env, world, row.box, box, row.push === 1, row.note, row.hash, row.expires, true));
  }
}

async function deliver(
  env: Env, world: World, number: string, box: Box, shows: boolean, note: string, named: string, expires: number,
  /** A held one, which may land in the reader's night: shown without sound or lighting the screen. */
  passive = false,
) {
  try {
    if ((await wake(env, world, box, shows, note, named, expires, passive)) === "gone") {
      // Only the address Apple was asked about: the phone may have said a new one since.
      const column = shows ? "alert" : "widget";
      await env.DB.prepare(`UPDATE boxes SET ${column} = NULL WHERE number = ? AND ${column} = ?`)
        .bind(number, box[column])
        .run();
    }
  } catch {
    // The note waits to be collected. An error would name an address, so none is logged.
  }
}

/**
 * Who's asking is settled by the signature before anything is said, so whoever can't sign hears the
 * same whether the box is there or not. The phone sends its key, which the number comes from, because
 * a box that's gone has none here to check against.
 */
async function owner(call: Call): Promise<string> {
  const number = text(call.fields.box, boxNumber);
  const given = call.fields.key == null ? null : text(call.fields.key, thirtyTwoBytes);
  const key = given ?? (await find(call.env, number))?.key;
  if (key === undefined || (await numberOf(key)) !== number) throw refused();
  await signedBy(key, call);
  return number;
}

/**
 * Erases the notes the owner says it has saved, then hands over what's waiting without erasing it: an
 * answer lost on the way loses nothing. A note nobody says they have ends by itself: in 48 hours, a held one in 30 days.
 * It says what passes the box has, so a phone notices a box another of its owner's phones remade.
 */
async function collect(call: Call): Promise<Response> {
  const { fields, env, world } = call;
  if (!Array.isArray(fields.have) || fields.have.length > notesAtOnce) throw notANote();
  const have = fields.have.map((hash) => text(hash, thirtyTwoBytes));
  const number = await owner(call);
  await heldHere(call, number);
  const box = await env.DB.prepare("SELECT passes, version FROM boxes WHERE number = ?")
    .bind(number)
    .first<{ passes: string; version: number }>();
  if (!box) throw boxGone();
  const now = world.now();
  await env.DB.prepare("UPDATE boxes SET week = ? WHERE number = ? AND week <> ?").bind(week(now), number, week(now)).run();
  if (have.length) {
    const marks = have.map(() => "?").join(",");
    await env.DB.prepare(`DELETE FROM notes WHERE box = ? AND hash IN (${marks})`).bind(number, ...have).run();
  }
  // A held one isn't there until its hour, for this answer in every part. Those of one hour come in the
  // order of their hashes, which says nothing.
  const waiting = await env.DB.prepare(
    "SELECT note FROM notes WHERE box = ? AND expires > ? AND ready <= ? ORDER BY ready, seq, hash LIMIT ?",
  )
    .bind(number, now, now, notesAtOnce + 1)
    .all<{ note: string }>();
  const notes = waiting.results.map((row) => row.note);
  return said(number, "ok", {
    notes: notes.slice(0, notesAtOnce),
    more: notes.length > notesAtOnce,
    passes: JSON.parse(box.passes),
    version: box.version,
  });
}

/** A box that was never heard of is closed too: an open may still be on its way. */
async function close(call: Call): Promise<Response> {
  const { env, world } = call;
  const number = await owner(call);
  // Starting fresh closes the older box from the iPhone that started.
  if (call.fields.take !== true) await heldHere(call, number);
  await env.DB.batch([
    ...erase(env, week(world.now()), "?", number),
    // The closed mark keeps the whole box from coming back, so its passes needn't be remembered.
    env.DB.prepare("DELETE FROM cancelled WHERE box = ?").bind(number),
    env.DB.prepare("DELETE FROM holders WHERE box = ?").bind(number),
    env.DB.prepare("INSERT INTO closed (hash, week) VALUES (?, ?) ON CONFLICT DO NOTHING").bind(
      await hashed(number),
      week(world.now()),
    ),
  ]);
  return said(number, "closed");
}

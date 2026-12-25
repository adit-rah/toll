// The call that makes a box and says who may write to it.
import { cancelledAtOnce, mostCancelled, mostLinkDays, mostLinks, mostPasses } from "./limits.ts";
import { mayOpen } from "./newboxes.ts";
import { Refusal, notANote, refused, boxGone, boxNumber, thirtyTwoBytes, deviceToken, text, hashed, numberOf, signedBy, find, week, type Call, type Fields } from "./call.ts";

/**
 * Makes a box, or changes one: which passes may write to it, and where to deliver. `version` names
 * the box as the caller last knew it. If it has changed since, nothing happens and the answer says
 * what's there now, so a late copy of a call, or a phone that's behind, undoes nothing.
 *
 * `cancelled` is the exception: it counts whatever the version, and for good. A pass named there is
 * never taken for this box again, and `passes` that hold one are kept without it. `spent` is the same
 * for the passes of links, each with the day its link ends: those are remembered only until then.
 */
export async function open(call: Call): Promise<Response> {
  const { fields, env, world, request } = call;
  const number = text(fields.box, boxNumber);
  const key = text(fields.key, thirtyTwoBytes);
  const alert = fields.alert == null ? null : text(fields.alert, deviceToken);
  const widget = fields.widget == null ? null : text(fields.widget, deviceToken);
  const version = fields.version;
  if (typeof version !== "number" || !Number.isSafeInteger(version) || version < 0) throw notANote();
  let cancelled: string[] = [];
  if (fields.cancelled != null) {
    if (!Array.isArray(fields.cancelled) || fields.cancelled.length > cancelledAtOnce) throw notANote();
    cancelled = fields.cancelled.map((pass) => text(pass, thirtyTwoBytes));
  }
  const today = Math.floor(world.now() / 86400);
  const spent: [string, number][] = [];
  if (fields.spent != null) {
    if (typeof fields.spent !== "object" || Array.isArray(fields.spent)) throw notANote();
    const links = Object.entries(fields.spent as Fields);
    if (links.length > cancelledAtOnce) throw notANote();
    for (const [pass, ends] of links) {
      if (typeof ends !== "number" || !Number.isSafeInteger(ends)) throw notANote();
      if (ends > today) spent.push([text(pass, thirtyTwoBytes), Math.min(ends, today + mostLinkDays)]);
    }
  }
  let passes: string | null = null;
  if (fields.passes != null) {
    if (!Array.isArray(fields.passes) || fields.passes.length > mostPasses) throw notANote();
    // In the order of their hashes, which says nothing about when each was made.
    passes = JSON.stringify([...new Set(fields.passes.map((pass) => text(pass, thirtyTwoBytes)))].sort());
  }

  const old = await find(env, number);
  if ((await numberOf(key)) !== number || (old && old.key !== key)) throw refused();
  await signedBy(key, call);
  const closed = await hashed(number);
  if (await env.DB.prepare("SELECT 1 AS yes FROM closed WHERE hash = ?").bind(closed).first()) {
    throw new Refusal(410, "closed");
  }
  if (!old && !(await mayOpen(env, request, world.now()))) throw new Refusal(429, "tooMany");

  // Each of the two lists has its own room, so links never push a person out.
  const room = (which: string, order: string, most: number) =>
    env.DB.prepare(
      `DELETE FROM cancelled WHERE box = ? AND ${which} AND hash NOT IN
       (SELECT hash FROM cancelled WHERE box = ? AND ${which} ORDER BY ${order} LIMIT ?)`,
    ).bind(number, number, most);
  const results = await env.DB.batch([
    env.DB.prepare(
      `INSERT INTO cancelled (box, hash, week, was, ends)
       SELECT ?, said.value ->> 0, ?, EXISTS (SELECT 1 FROM boxes, json_each(boxes.passes) AS held
                                             WHERE number = ? AND held.value = said.value ->> 0), said.value ->> 1
       FROM json_each(?) AS said WHERE true
       ON CONFLICT (box, hash) DO NOTHING`,
    ).bind(number, week(world.now()), number, JSON.stringify([...cancelled.map((pass) => [pass, null]), ...spent])),
    room("ends IS NULL", "was DESC, rowid DESC", mostCancelled),
    room("ends IS NOT NULL", "rowid DESC", mostLinks),
    // A new box has to say its passes. One that isn't new keeps what a call leaves out.
    env.DB.prepare(
      `INSERT INTO boxes (number, key, alert, widget, passes, version, week, bare)
       SELECT ?, ?, ?, ?, COALESCE(?, '[]'), ? + 1, ?, IIF(COALESCE(?, '[]') = '[]', ?, NULL)
       WHERE NOT EXISTS (SELECT 1 FROM closed WHERE hash = ?)
         AND (? IS NOT NULL OR EXISTS (SELECT 1 FROM boxes WHERE number = ?))
       ON CONFLICT (number) DO UPDATE SET
         alert = COALESCE(excluded.alert, boxes.alert), widget = COALESCE(excluded.widget, boxes.widget),
         passes = COALESCE(?, boxes.passes), version = excluded.version, week = excluded.week,
         bare = IIF(COALESCE(?, boxes.passes) = '[]', COALESCE(boxes.bare, ?), NULL)
       WHERE boxes.version = excluded.version - 1
       RETURNING 1 AS yes`,
    ).bind(
      number, key, alert, widget, passes, version, week(world.now()), passes, today,
      closed, passes, number,
      passes, passes, today,
    ),
    // Whatever was just said or said before: nothing cancelled is left among the passes.
    env.DB.prepare(
      `UPDATE boxes SET
         passes = (SELECT json_group_array(value) FROM json_each(boxes.passes)
                   WHERE value NOT IN (SELECT hash FROM cancelled WHERE box = number)),
         bare = IIF(EXISTS (SELECT 1 FROM json_each(boxes.passes)
                            WHERE value NOT IN (SELECT hash FROM cancelled WHERE box = number)),
                    NULL, COALESCE(bare, ?))
       WHERE number = ?`,
    ).bind(today, number),
    env.DB.prepare(
      `DELETE FROM counts WHERE box = ?
       AND pass NOT IN (SELECT value FROM boxes, json_each(boxes.passes) WHERE number = ?)`,
    ).bind(number, number),
  ]);
  // Named back, so a phone with an old list learns who it no longer has.
  const found = await env.DB.prepare(
    "SELECT hash FROM cancelled WHERE box = ? AND hash IN (SELECT value FROM json_each(?))",
  )
    .bind(number, passes ?? "[]")
    .all<{ hash: string }>();
  const gone = found.results.map((row) => row.hash);
  if (!results[3]!.results.length) {
    const there = await env.DB.prepare("SELECT passes, version FROM boxes WHERE number = ?")
      .bind(number)
      .first<{ passes: string; version: number }>();
    if (!there) throw boxGone();
    const state = { version: there.version, passes: JSON.parse(there.passes) };
    throw new Refusal(409, "old", gone.length ? { ...state, cancelled: gone } : state);
  }
  if (gone.length) return Response.json({ cancelled: gone });
  return new Response(null, { status: 204 });
}

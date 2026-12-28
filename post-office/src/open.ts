// The call that makes a box and says who may write to it.
import { cancelledAtOnce, mostCancelled, mostLinkDays, mostLinks, mostPasses } from "./limits.ts";
import { mayOpen } from "./newboxes.ts";
import { Refusal, said, notANote, refused, boxGone, markOf, heldHere, boxNumber, thirtyTwoBytes, deviceToken, text, hashed, numberOf, signedBy, find, week, type Call, type Fields } from "./call.ts";

/**
 * Makes a box, or changes one: which passes may write to it, and where to deliver. `version` names
 * the box as the caller last knew it. If it has changed since, nothing happens and the answer says
 * what's there now, so a late copy of a call, or a phone that's behind, undoes nothing.
 *
 * `cancelled` is the exception: it counts whatever the version, and for good. A pass named there is
 * never taken for this box again, and `passes` that hold one are kept without it. `spent` is the same
 * for the passes of links, each with the day its link ends: those are remembered only until then.
 *
 * `take` moves a box to the iPhone asking. It changes no pass but those cancelled, and answers with
 * what the box has and everything that's cancelled.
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

  let until = "{}";
  if (fields.until != null) {
    if (typeof fields.until !== "object" || Array.isArray(fields.until)) throw notANote();
    const links = Object.entries(fields.until as Fields);
    if (links.length > mostPasses) throw notANote();
    const days = links.map(([pass, day]) => {
      if (typeof day !== "number" || !Number.isSafeInteger(day)) throw notANote();
      return [text(pass, thirtyTwoBytes), Math.min(day, today + mostLinkDays)] as const;
    });
    until = JSON.stringify(Object.fromEntries(days.sort(([a], [b]) => (a < b ? -1 : 1))));
  }

  const zone = fields.zone ?? null;
  if (zone !== null && !(typeof zone === "number" && zone % 15 === 0 && zone >= -720 && zone <= 840)) throw notANote();

  const old = await find(env, number);
  if ((await numberOf(key)) !== number || (old && old.key !== key)) throw refused();
  await signedBy(key, call);
  const closed = await hashed(number);
  if (await env.DB.prepare("SELECT 1 AS yes FROM closed WHERE hash = ?").bind(closed).first()) {
    throw new Refusal(410, "closed");
  }
  const mark = markOf(fields);
  const take = fields.take === true;
  if (take && !mark) throw notANote();
  if (!take) await heldHere(call, number);
  if (!old && !(await mayOpen(env, request, world.now()))) throw new Refusal(429, "tooMany");
  const moving = take && old !== null;

  // Each of the two lists has its own room, so links never push a person out.
  const room = (which: string, order: string, most: number) =>
    env.DB.prepare(
      `DELETE FROM cancelled WHERE box = ? AND ${which} AND hash NOT IN
       (SELECT hash FROM cancelled WHERE box = ? AND ${which} ORDER BY ${order} LIMIT ?)`,
    ).bind(number, number, most);
  const results = await env.DB.batch([
    // Ahead of everything it guards. A box nobody holds goes to the first iPhone that says its mark.
    env.DB.prepare(
      `INSERT INTO holders (box, mark, week) SELECT ?, ?, ? WHERE ? IS NOT NULL
       ON CONFLICT (box) DO UPDATE SET mark = excluded.mark, week = excluded.week WHERE ?`,
    ).bind(number, mark, week(world.now()), mark, take ? 1 : 0),
    env.DB.prepare(
      `INSERT INTO cancelled (box, hash, week, was, ends, seq)
       SELECT ?, said.value ->> 0, ?, EXISTS (SELECT 1 FROM boxes, json_each(boxes.passes) AS held
                                             WHERE number = ? AND held.value = said.value ->> 0), said.value ->> 1,
              said.key + 1 + COALESCE((SELECT MAX(seq) FROM cancelled WHERE box = ?), 0)
       FROM json_each(?) AS said WHERE true
       ON CONFLICT (box, hash) DO NOTHING`,
    ).bind(number, week(world.now()), number, number, JSON.stringify([...cancelled.map((pass) => [pass, null]), ...spent])),
    room("ends IS NULL", "was DESC, seq DESC", mostCancelled),
    room("ends IS NOT NULL", "seq DESC", mostLinks),
    // A new box has to say its passes. One that isn't new keeps what a call leaves out.
    env.DB.prepare(
      `INSERT INTO boxes (number, key, alert, widget, passes, until, version, week, bare, zone, newzone, zoneday)
       SELECT ?, ?, ?, ?, COALESCE(?, '[]'), ?, ? + 1, ?, IIF(COALESCE(?, '[]') = '[]', ?, NULL),
         COALESCE(?, 0), COALESCE(?, 0), ?
       WHERE NOT EXISTS (SELECT 1 FROM closed WHERE hash = ?)
         AND NOT EXISTS (SELECT 1 FROM holders WHERE box = ? AND mark IS NOT ?)
         AND (? IS NOT NULL OR EXISTS (SELECT 1 FROM boxes WHERE number = ?))
       ON CONFLICT (number) DO UPDATE SET
         alert = COALESCE(excluded.alert, boxes.alert), widget = COALESCE(excluded.widget, boxes.widget),
         passes = COALESCE(?, boxes.passes), until = IIF(? IS NULL, boxes.until, excluded.until),
         version = excluded.version, week = excluded.week,
         zone = IIF(boxes.zoneday < ?, boxes.newzone, boxes.zone),
         newzone = COALESCE(?, boxes.newzone),
         zoneday = IIF(? IS NULL OR ? = boxes.newzone, boxes.zoneday, ?),
         bare = IIF(COALESCE(?, boxes.passes) = '[]', COALESCE(boxes.bare, ?), NULL)
       WHERE boxes.version = excluded.version - 1 AND NOT ?
       RETURNING 1 AS yes`,
    ).bind(
      number, key, alert, widget, passes, until, version, week(world.now()), passes, today, zone, zone, today,
      closed, number, mark, passes, number,
      passes, passes, today, zone, zone, zone, today, passes, today, moving ? 1 : 0,
    ),
    // The old iPhone's addresses go: nothing is pushed to it for this box again.
    env.DB.prepare(
      "UPDATE boxes SET alert = ?, widget = ?, version = version + 1, week = ? WHERE number = ? AND ?",
    ).bind(alert, widget, week(world.now()), number, moving ? 1 : 0),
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
  if (moving) return said(number, "ok", await everything(call, number));
  // Named back, so a phone with an old list learns who it no longer has.
  const found = await env.DB.prepare(
    "SELECT hash, ends FROM cancelled WHERE box = ? AND hash IN (SELECT value FROM json_each(?))",
  )
    .bind(number, passes ?? "[]")
    .all<Gone>();
  const gone = apart(found.results);
  if (!results[4]!.results.length) {
    const there = await env.DB.prepare("SELECT passes, version FROM boxes WHERE number = ?")
      .bind(number)
      .first<{ passes: string; version: number }>();
    if (!there) throw boxGone();
    const state = { version: there.version, passes: JSON.parse(there.passes) };
    throw new Refusal(409, "changed", { ...state, ...gone });
  }
  return said(number, "ok", found.results.length ? gone : {});
}

/** What a box's new holder needs: its passes, and every one that's gone for good. */
async function everything({ env }: Call, number: string) {
  const box = await env.DB.prepare("SELECT passes, version FROM boxes WHERE number = ?")
    .bind(number)
    .first<{ passes: string; version: number }>();
  if (!box) throw boxGone();
  const gone = await env.DB.prepare("SELECT hash, ends FROM cancelled WHERE box = ?").bind(number).all<Gone>();
  return { passes: JSON.parse(box.passes), version: box.version, ...apart(gone.results) };
}

interface Gone {
  hash: string;
  ends: number | null;
}

/** People removed, and links' passes, each with its link's last day: a phone must not take one for the other. */
function apart(gone: Gone[]) {
  const people = gone.filter((row) => row.ends === null).map((row) => row.hash);
  const links = gone.filter((row) => row.ends !== null).map((row) => [row.hash, row.ends]);
  return {
    ...(people.length ? { cancelled: people } : {}),
    ...(links.length ? { spent: Object.fromEntries(links) } : {}),
  };
}

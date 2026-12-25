// Every hour: ended notes, old counts, and the boxes nobody needs.
import { daysCounted, daysWithoutPass, sweptAtOnce, weeksRemembered, weeksUnopened } from "./limits.ts";
import type { Env } from "./platform.ts";

/**
 * Everything about the boxes `which` picks, the boxes last. What was cancelled stays, counted from now.
 */
export const erase = (env: Env, week: number, which: string, ...values: (string | number)[]) => [
  ...["cancelled", "holders"].map((table) =>
    env.DB.prepare(`UPDATE ${table} SET week = ? WHERE box IN (${which})`).bind(week, ...values),
  ),
  ...[
    ...["notes", "sent", "counts"].map((table) => `DELETE FROM ${table} WHERE box IN (${which})`),
    `DELETE FROM boxes WHERE number IN (${which}) RETURNING 1 AS yes`,
  ].map((sql) => env.DB.prepare(sql).bind(...values)),
];

export async function sweep(env: Env, now: number): Promise<void> {
  const day = Math.floor(now / 86400);
  const week = Math.floor(day / 7);
  const unopened = week - weeksUnopened;
  await env.DB.batch([
    env.DB.prepare("DELETE FROM notes WHERE expires <= ?").bind(now),
    env.DB.prepare("DELETE FROM sent WHERE expires <= ?").bind(now),
    env.DB.prepare("DELETE FROM closed WHERE week <= ?").bind(week - weeksRemembered),
    env.DB.prepare("DELETE FROM cancelled WHERE week <= ? AND box NOT IN (SELECT number FROM boxes)")
      .bind(week - weeksRemembered),
    env.DB.prepare("DELETE FROM holders WHERE week <= ? AND box NOT IN (SELECT number FROM boxes)")
      .bind(week - weeksRemembered),
    env.DB.prepare("DELETE FROM cancelled WHERE ends <= ?").bind(day),
    env.DB.prepare("DELETE FROM counts WHERE hour < ?").bind(Math.floor(now / 3600) - 24),
    env.DB.prepare("DELETE FROM meter WHERE day < ?").bind(day - daysCounted),
  ]);
  // Many at a time, whatever their number: one run may only ask the database so often.
  const old = "SELECT number FROM boxes WHERE week <= ? OR bare <= ? ORDER BY number LIMIT ?";
  for (let round = 0; round < 90; round++) {
    const done = await env.DB.batch(erase(env, week, old, unopened, day - daysWithoutPass, sweptAtOnce));
    if (done.at(-1)!.results.length < sweptAtOnce) break;
  }
}

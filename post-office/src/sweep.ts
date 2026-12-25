// Every hour: ended notes, old counts, and the boxes nobody needs.
import { daysWithoutPass, sweptAtOnce, weeksUnopened } from "./limits.ts";
import type { Env } from "./platform.ts";

/** Everything about the boxes `which` picks, the boxes last. */
export const erase = (env: Env, which: string, ...values: (string | number)[]) =>
  [
    ...["notes", "sent", "counts"].map((table) => `DELETE FROM ${table} WHERE box IN (${which})`),
    `DELETE FROM boxes WHERE number IN (${which}) RETURNING 1 AS yes`,
  ].map((sql) => env.DB.prepare(sql).bind(...values));

export async function sweep(env: Env, now: number): Promise<void> {
  const day = Math.floor(now / 86400);
  const unopened = Math.floor(day / 7) - weeksUnopened;
  await env.DB.batch([
    env.DB.prepare("DELETE FROM notes WHERE expires <= ?").bind(now),
    env.DB.prepare("DELETE FROM sent WHERE expires <= ?").bind(now),
    env.DB.prepare("DELETE FROM closed WHERE week <= ?").bind(unopened),
    env.DB.prepare("DELETE FROM counts WHERE hour < ?").bind(Math.floor(now / 3600) - 24),
  ]);
  // Many at a time, whatever their number: one run may only ask the database so often.
  const old = "SELECT number FROM boxes WHERE week <= ? OR bare <= ? ORDER BY number LIMIT ?";
  for (let round = 0; round < 90; round++) {
    const done = await env.DB.batch(erase(env, old, unopened, day - daysWithoutPass, sweptAtOnce));
    if (done.at(-1)!.results.length < sweptAtOnce) break;
  }
}

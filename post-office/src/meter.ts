// The ceiling on what the server may cost, and the numbers the watch reads. Counts only: nothing here
// knows a box, an address or a time finer than a day.
import { mostCallsADay } from "./limits.ts";
import type { Database, Env } from "./platform.ts";

export const day = (now: number) => Math.floor(now / 86400);
export const ceiling = (env: { MOST_CALLS?: string }) => Number(env.MOST_CALLS ?? mostCallsADay);

/** The day each database was last found full, so turning a call away then costs no query. */
const full = new WeakMap<Database, number>();

/** Counts a call in, or says today has had all it may. A count that can't be written lets nothing in. */
export async function mayTake(env: Env, now: number): Promise<boolean> {
  const most = ceiling(env);
  if (most <= 0 || full.get(env.DB) === day(now)) return false;
  const counted = await env.DB.prepare(
    `INSERT INTO meter (day, taken, turned) SELECT ?, 1, 0 WHERE true
     ON CONFLICT (day) DO UPDATE SET taken = taken + 1 WHERE taken < ?
     RETURNING taken`,
  )
    .bind(day(now), most)
    .first();
  if (!counted) full.set(env.DB, day(now));
  return counted !== null;
}

/** One that was counted in and then not done. */
export const turnedAway = async (env: Env, now: number) =>
  env.DB.prepare("UPDATE meter SET turned = turned + 1 WHERE day = ?").bind(day(now)).run();

const checked = new WeakMap<Database, { at: number; isUp: boolean }>();

/**
 * Whether the database can still be written. Asked by anyone, so it says only that, and looks once a
 * minute however often it's asked.
 */
export async function isUp(env: Env, now: number): Promise<boolean> {
  const last = checked.get(env.DB);
  if (last && now - last.at < 60) return last.isUp;
  let up = true;
  try {
    await env.DB.prepare(
      `INSERT INTO meter (day, taken, turned) SELECT ?, 0, 0 WHERE true
       ON CONFLICT (day) DO UPDATE SET taken = taken`,
    )
      .bind(day(now))
      .run();
  } catch {
    up = false;
  }
  checked.set(env.DB, { at: now, isUp: up });
  return up;
}

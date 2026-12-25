// Every hour: ended notes, yesterday's counts, and boxes nobody has opened for 90 days.
import { erase } from "./calls.ts";
import { weeksUnopened } from "./limits.ts";
import type { Env } from "./platform.ts";

export async function sweep(env: Env, now: number): Promise<void> {
  await env.DB.batch([
    env.DB.prepare("DELETE FROM notes WHERE expires <= ?").bind(now),
    env.DB.prepare("DELETE FROM sent WHERE expires <= ?").bind(now),
    env.DB.prepare("DELETE FROM closed WHERE week <= ?").bind(Math.floor(now / 86400 / 7) - weeksUnopened),
    env.DB.prepare("DELETE FROM counts WHERE day < ?").bind(Math.floor(now / 86400)),
  ]);
  const old = await env.DB.prepare("SELECT number FROM boxes WHERE week <= ?")
    .bind(Math.floor(now / 86400 / 7) - weeksUnopened)
    .all<{ number: string }>();
  for (const { number } of old.results) await env.DB.batch(erase(env, number));
}

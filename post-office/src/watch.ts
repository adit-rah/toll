// A second Worker, run by the clock, that emails one person when the server is down, turning
// everyone away or near its ceiling. An email holds counts and a status, never anything about a box or
// a person. Nothing here writes a log line, and nothing may.
import { ceiling, day } from "./meter.ts";
import type { Database, World } from "./platform.ts";

export interface WatchEnv {
  DB: Database;
  /** Cloudflare's own sending, from the account's domain. */
  EMAIL: { send(mail: { to: string; from: string; subject: string; text: string }): Promise<unknown> };
  ALARM_TO: string;
  ALARM_FROM: string;
  /** The server's address, without a slash at the end. */
  SERVER: string;
  MOST_CALLS?: string;
}

/** How long before the same alarm is sent again while it lasts. */
const again = 6 * 3600;
/** Turned away since the last look, and at least half of the calls in it. */
const manyTurned = 10;

type Count = { at: number; taken: number; turned: number };

const read = (env: WatchEnv, what: string) =>
  env.DB.prepare("SELECT at, taken, turned FROM watched WHERE what = ?").bind(what).first<Count>();
const write = async (env: WatchEnv, what: string, at: number, taken = 0, turned = 0) =>
  env.DB.prepare(
    `INSERT INTO watched (what, at, taken, turned) VALUES (?, ?, ?, ?)
     ON CONFLICT (what) DO UPDATE SET at = excluded.at, taken = excluded.taken, turned = excluded.turned`,
  )
    .bind(what, at, taken, turned)
    .run();

async function answers(env: WatchEnv, world: World): Promise<number> {
  try {
    return (await world.fetch(`${env.SERVER}/up`, { method: "GET" })).status;
  } catch {
    return 0;
  }
}

/** What's wrong with today's counts. Its own `at` is the day they were last looked at. */
async function counted(env: WatchEnv, now: number): Promise<[string, string][]> {
  const today = day(now);
  const most = ceiling(env);
  const row = (await env.DB.prepare("SELECT taken, turned FROM meter WHERE day = ?").bind(today).first<Count>()) ??
    { taken: 0, turned: 0 };
  const before = await read(env, "last");
  const since = before?.at === today ? before : { taken: 0, turned: 0 };
  const taken = row.taken - since.taken;
  const turned = row.turned - since.turned;
  await write(env, "last", today, row.taken, row.turned);

  const wrong: [string, string][] = [];
  if (row.taken >= most) {
    wrong.push(["full", `Today's ceiling is reached: ${row.taken} calls of ${most}. Every call is refused until midnight UTC.`]);
  } else if (row.taken >= most / 2) {
    wrong.push(["half", `${row.taken} calls today, over half of the ceiling of ${most}.`]);
  }
  if (turned >= manyTurned && turned * 2 >= taken) {
    wrong.push(["turning", `${turned} of the last ${taken} calls were turned away.`]);
  }
  return wrong;
}

export async function watch(env: WatchEnv, world: World): Promise<void> {
  const now = world.now();
  const wrong: [string, string][] = [];
  const status = await answers(env, world);
  if (status !== 200) wrong.push(["down", `The server did not pass its check. Status ${status} (0 is no answer).`]);
  try {
    wrong.push(...(await counted(env, now)));
  } catch {
    wrong.push(["database", "The database could not be read."]);
  }
  for (const [what, text] of wrong) {
    let due: boolean;
    try {
      const sent = await read(env, what);
      due = !sent || now - sent.at >= again;
    } catch {
      // Nowhere to note what was sent: once an hour rather than at every look.
      due = Math.floor(now / 60) % 60 < 15;
    }
    if (!due) continue;
    await env.EMAIL.send({ to: env.ALARM_TO, from: env.ALARM_FROM, subject: `post office: ${what}`, text });
    // Noted only once it's gone, so one that couldn't be sent is tried at the next look.
    await write(env, what, now).catch(() => {});
  }
}

export default {
  async scheduled(_event: unknown, env: WatchEnv): Promise<void> {
    await watch(env, { fetch: (url, init) => fetch(url, init), now: () => Math.floor(Date.now() / 1000) });
  },
};

// The little of Cloudflare's runtime that's used, so no package is needed for its types.
export interface Statement {
  bind(...values: (string | number | null)[]): Statement;
  first<Row>(): Promise<Row | null>;
  all<Row>(): Promise<{ results: Row[] }>;
  run(): Promise<unknown>;
}

export interface Database {
  prepare(sql: string): Statement;
  /** All of them, or none, on one connection. Hands back each one's rows. */
  batch(statements: Statement[]): Promise<{ results: unknown[] }[]>;
}

export interface Env {
  DB: Database;
  APPLE_KEY?: string;
  APPLE_KEY_ID?: string;
  APPLE_TEAM_ID?: string;
  APPLE_TOPIC?: string;
  APPLE_HOST?: string;
  /** For tests: how many boxes there may be. */
  MOST_BOXES?: string;
  /** How many calls a day, if not `mostCallsADay`. 0 turns every call away. */
  MOST_CALLS?: string;
}

export interface Context {
  waitUntil(work: Promise<unknown>): void;
}

/** What reaches Apple, and what time it is. Tests put their own in both. */
export interface World {
  fetch: (url: string, init: RequestInit) => Promise<Response>;
  now: () => number; // seconds
}

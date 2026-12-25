// The real server code on this machine: its SQL on Node's SQLite, and a pretend Apple.
import { createHash, generateKeyPairSync, randomBytes, sign, type KeyObject } from "node:crypto";
import { readFileSync } from "node:fs";
import { DatabaseSync } from "node:sqlite";
import { postOffice } from "../src/index.ts";
import type { Database, Env, Statement } from "../src/platform.ts";

export function database() {
  const sqlite = new DatabaseSync(":memory:");
  sqlite.exec(readFileSync(new URL("../schema.sql", import.meta.url), "utf8"));
  const statement = (sql: string, values: (string | number | null)[] = []): Statement => ({
    bind: (...bound) => statement(sql, bound),
    first: async <Row>() => (sqlite.prepare(sql).all(...values)[0] as Row) ?? null,
    all: async <Row>() => ({ results: sqlite.prepare(sql).all(...values) as Row[] }),
    run: async () => sqlite.prepare(sql).run(...values),
  });
  const db: Database = {
    prepare: (sql) => statement(sql),
    batch: async (statements) => {
      sqlite.exec("BEGIN");
      try {
        const results = [];
        for (const one of statements) results.push(await one.all());
        sqlite.exec("COMMIT");
        return results;
      } catch (error) {
        sqlite.exec("ROLLBACK");
        throw error;
      }
    },
  };
  /** Every row of every table. */
  const dump = () =>
    Object.fromEntries(
      ["boxes", "counts", "notes", "sent", "cancelled", "holders", "closed"].map((table) => [table, sqlite.prepare(`SELECT * FROM ${table}`).all()]),
    );
  return { db, dump };
}

export interface Push {
  url: string;
  headers: Record<string, string>;
  body: string;
}

export function office(start = 1_800_000_000) {
  const clock = { now: start };
  const pushes: Push[] = [];
  const apple = { status: 200 };
  const { db, dump } = database();
  const key = generateKeyPairSync("ec", { namedCurve: "P-256" });
  const env: Env = {
    DB: db,
    APPLE_KEY: key.privateKey.export({ type: "pkcs8", format: "pem" }) as string,
    APPLE_KEY_ID: "KEYID12345",
    APPLE_TEAM_ID: "TEAMID1234",
    APPLE_TOPIC: "example.app",
    APPLE_HOST: "https://apple.invalid",
  };
  const worker = postOffice({
    now: () => clock.now,
    fetch: async (url, init) => {
      pushes.push({ url, headers: init.headers as Record<string, string>, body: init.body as string });
      return new Response(null, { status: apple.status });
    },
  });
  let pending: Promise<unknown>[] = [];
  const context = { waitUntil: (work: Promise<unknown>) => void pending.push(work) };
  const settle = async () => {
    await Promise.all(pending);
    pending = [];
  };
  const send = async (request: Request) => {
    const response = await worker.fetch(request, env, context);
    await settle();
    return response;
  };
  const sweepNow = async () => {
    await worker.scheduled({}, env, context);
    await settle();
  };
  return { clock, env, pushes, apple, dump, send, sweepNow, appleKey: key.publicKey, worker };
}

export type Office = ReturnType<typeof office>;

export const numberOf = (key: string) =>
  createHash("sha256").update(Buffer.from(key, "base64url")).digest().subarray(0, 16).toString("base64url");
export const random = (length: number) => randomBytes(length).toString("base64url");
export const token = () => randomBytes(32).toString("hex");
export const note = () => randomBytes(1024).toString("base64");
export const named = (sealed: string) => createHash("sha256").update(Buffer.from(sealed, "base64")).digest("base64url");

/** As much of a phone as the server can tell apart: a box, a signing key, addresses and passes. */
export function phone(server: Office) {
  const keys = generateKeyPairSync("ed25519");
  const key = keys.publicKey.export({ format: "jwk" }).x!;
  const box = numberOf(key);
  let version = 0;
  const post = (path: string, body: string, signature?: string) =>
    server.send(
      new Request(`https://post.invalid${path}`, {
        method: "POST",
        headers: signature ? { signature } : {},
        body,
      }),
    );
  const signed = (path: string, fields: object, signer: KeyObject = keys.privateKey) => {
    // As the phone does, a call that only reads or closes says whose key signed it.
    const own = path === "/open" ? {} : { key };
    const body = JSON.stringify({ box, stamp: server.clock.now, ...own, ...fields });
    return post(path, body, sign(null, Buffer.from(`${path}\n${body}`), signer).toString("base64"));
  };
  return {
    box,
    key,
    alert: token(),
    widget: token(),
    post,
    signed,
    open(passes: string[] = [], extra: object = {}) {
      return signed("/open", { key, version: ++version, alert: this.alert, widget: this.widget, passes, ...extra });
    },
    leave(to: string, pass: string, sealed = note(), shows = false) {
      return post("/leave", JSON.stringify({ box: to, pass, note: sealed, shows }));
    },
    /** What's waiting, having said it has `have`. Nothing is erased that it doesn't name. */
    async collect(have: string[] = []) {
      const response = await signed("/collect", { have: have.map(named) });
      return response.ok ? ((await response.json()) as { notes: string[] }).notes : response.status;
    },
    close: () => signed("/close", {}),
  };
}

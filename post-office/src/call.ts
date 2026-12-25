// What every call reads and checks. Nothing here writes a log line, and nothing may.
import { base64url, fromBase64 } from "./apple.ts";
import { clockSlack } from "./limits.ts";
import type { Context, Env, World } from "./platform.ts";

export interface Box {
  key: string;
  alert: string | null;
  widget: string | null;
}

export type Fields = Record<string, unknown>;

export class Refusal extends Error {
  status: number;
  code: string;
  extra: Fields;
  /** The box that was asked about, once it's been read. */
  box: string | undefined;
  constructor(status: number, code: string, extra: Fields = {}) {
    super(code);
    this.status = status;
    this.code = code;
    this.extra = extra;
  }
}

export const notANote = () => new Refusal(400, "notANote");
export const refused = () => new Refusal(403, "refused");
export const boxGone = () => new Refusal(404, "gone");

/** The phone acts on nothing but this: the word, and the box it asked about. */
export const said = (box: unknown, word: string, extra: Fields = {}, status = 200) =>
  Response.json({ ...extra, box, word }, { status });

export const boxNumber = /^[A-Za-z0-9_-]{22}$/;
export const thirtyTwoBytes = /^[A-Za-z0-9_-]{43}$/;
export const deviceToken = /^[0-9a-f]{16,200}$/;

export function text(value: unknown, shape: RegExp): string {
  if (typeof value !== "string" || !shape.test(value)) throw notANote();
  return value;
}

export const sha256 = async (data: string | Uint8Array<ArrayBuffer>) =>
  new Uint8Array(await crypto.subtle.digest("SHA-256", typeof data === "string" ? new TextEncoder().encode(data) : data));
export const hashed = async (data: string | Uint8Array<ArrayBuffer>) => base64url(await sha256(data));

/** A box's number comes from its owner's key, so nobody with another key can ever open it. */
export const numberOf = async (key: string) => base64url((await sha256(fromBase64(key))).slice(0, 16));

export interface Call {
  fields: Fields;
  path: string;
  body: string;
  request: Request;
  env: Env;
  context: Context;
  world: World;
}

/** The owner signs the path and the body, so a signature for one call is no use for another. */
export async function signedBy(key: string, call: Call): Promise<void> {
  const stamp = call.fields.stamp;
  if (typeof stamp !== "number") throw refused();
  let valid = false;
  try {
    const verifier = await crypto.subtle.importKey("raw", fromBase64(key), { name: "Ed25519" }, false, ["verify"]);
    valid = await crypto.subtle.verify(
      { name: "Ed25519" },
      verifier,
      fromBase64(call.request.headers.get("signature") ?? ""),
      new TextEncoder().encode(`${call.path}\n${call.body}`),
    );
  } catch {
    valid = false;
  }
  if (!valid) throw refused();
  const now = call.world.now();
  if (Math.abs(now - stamp) > clockSlack) throw new Refusal(401, "stale", { now });
}

/** The mark of the iPhone that's asking. */
export const markOf = (fields: Fields) => (fields.holder == null ? null : text(fields.holder, boxNumber));

/**
 * One iPhone acts for a box. From any other nothing is changed and nothing handed over, unless the
 * person moves the box to it. Asked only once the signature has said this is the owner.
 */
export async function heldHere(call: Call, number: string): Promise<void> {
  const holder = await call.env.DB.prepare("SELECT mark FROM holders WHERE box = ?").bind(number).first<{ mark: string }>();
  if (holder && holder.mark !== markOf(call.fields)) throw new Refusal(409, "moved");
}

export const find = (env: Env, number: string) =>
  env.DB.prepare("SELECT key, alert, widget FROM boxes WHERE number = ?").bind(number).first<Box>();

export const week = (now: number) => Math.floor(now / 86400 / 7);

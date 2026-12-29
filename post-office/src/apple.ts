// Asks Apple to wake a phone. It's told where, what kind of push, and the sealed note: no words,
// no name, nothing about who it's from.
import type { Env, World } from "./platform.ts";

export interface Address {
  alert: string | null;
  widget: string | null;
}

/** `shows` asks for a notification the phone rewrites. Otherwise only the widget is refreshed. */
export async function wake(
  env: Env,
  world: World,
  address: Address,
  shows: boolean,
  note: string,
  /** The same for the same note, so Apple shows it once. A hash of what Apple is already given. */
  once: string,
  expires: number,
  passive = false,
): Promise<"gone" | "sent" | "not sent"> {
  const token = shows ? address.alert : address.widget;
  if (!token || !env.APPLE_KEY || !env.APPLE_TOPIC) return "not sent";
  const payload = shows
    ? // The words are the app's own, looked up on the phone. The phone's extension opens `n`.
      {
        aps: {
          alert: { "loc-key": "FRIEND_NOTE" }, "mutable-content": 1,
          ...(passive && { "interruption-level": "passive" }),
        },
        n: note,
      }
    : { aps: { "content-changed": true } };
  const response = await world.fetch(`${env.APPLE_HOST}/3/device/${token}`, {
    method: "POST",
    headers: {
      authorization: `bearer ${await providerToken(env, world.now())}`,
      "apns-push-type": shows ? "alert" : "widgets",
      "apns-topic": shows ? env.APPLE_TOPIC : `${env.APPLE_TOPIC}.push-type.widgets`,
      "apns-expiration": String(expires),
      "apns-collapse-id": once,
    },
    body: JSON.stringify(payload),
  });
  if (response.status === 410) return "gone";
  return response.ok ? "sent" : "not sent";
}

// Apple refuses a token made more than an hour ago, and one remade too often.
let cached: { key: string; made: number; token: string } | undefined;

async function providerToken(env: Env, now: number): Promise<string> {
  const id = `${env.APPLE_KEY_ID}/${env.APPLE_TEAM_ID}/${env.APPLE_KEY}`;
  if (cached && cached.key === id && now - cached.made < 2400 && now >= cached.made) return cached.token;
  const der = fromBase64(env.APPLE_KEY!.replace(/-----[^-]+-----|\s/g, ""));
  const key = await crypto.subtle.importKey("pkcs8", der, { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
  const header = base64url(JSON.stringify({ alg: "ES256", kid: env.APPLE_KEY_ID }));
  const claims = base64url(JSON.stringify({ iss: env.APPLE_TEAM_ID, iat: now }));
  const signature = await crypto.subtle.sign(
    { name: "ECDSA", hash: "SHA-256" },
    key,
    new TextEncoder().encode(`${header}.${claims}`),
  );
  cached = { key: id, made: now, token: `${header}.${claims}.${base64url(new Uint8Array(signature))}` };
  return cached.token;
}

export function fromBase64(text: string): Uint8Array<ArrayBuffer> {
  return Uint8Array.from(atob(text.replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0));
}

export function base64url(data: string | Uint8Array): string {
  const bytes = typeof data === "string" ? new TextEncoder().encode(data) : data;
  return btoa(String.fromCharCode(...bytes)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

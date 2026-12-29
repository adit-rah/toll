// The sender's phone names the release: its own next noon or 6 pm.
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { test } from "node:test";
import { office, phone, random } from "./office.ts";

const midnight = 20_834 * 86400;
const at = (hour: number) => midnight + hour * 3600;
/** As the sender's phone works it out, five hours behind UTC. */
const nextSlot = (now: number) =>
  [0, 1].flatMap((day) => [12, 18].map((hour) => at(day * 24 + hour + 5))).find((slot) => slot > now)!;

test("a reader's choice of clock can't tell a sender's night from their evening", async () => {
  const released: number[] = [];
  // For a sender five hours behind UTC: 9 in the evening, and 2 at night.
  for (const handedIn of [at(2), at(7)]) {
    const server = office(at(1));
    const reader = phone(server);
    const pass = random(32);
    const passes = [createHash("sha256").update(pass).digest("base64url")];
    await reader.signed("/open", { key: reader.key, version: 0, passes });
    server.clock.now = handedIn;
    await reader.leave(reader.box, pass);
    await reader.post("/leave", JSON.stringify({ box: reader.box, pass, shows: false, held: true, at: nextSlot(handedIn),
      note: Buffer.alloc(1024, 7).toString("base64") }));
    const collect = async () => (await (await reader.signed("/collect", { have: [] })).json()) as { notes: string[] };
    while ((await collect()).notes.length < 2) server.clock.now += 3600;
    released.push(server.clock.now);
  }
  assert.equal(released[0], released[1]);
});

// Someone removed stays removed, whichever phone speaks next and whatever has been erased.
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { test } from "node:test";
import { note, office, phone, random } from "./office.ts";

const hash = (pass: string) => createHash("sha256").update(pass).digest("base64url");

async function removed() {
  const server = office();
  const sam = phone(server);
  const noor = phone(server);
  const [pass, other] = [random(32), random(32)];
  const open = (version: number, passes: string[], cancelled?: string[]) =>
    sam.signed("/open", { key: sam.key, version, passes: passes.map(hash), cancelled: cancelled?.map(hash) });
  const passes = () => JSON.parse((server.dump().boxes as { passes: string }[])[0]!.passes) as string[];
  const delivered = async (from: string) => {
    const before = server.dump().notes!.length;
    assert.equal((await noor.leave(sam.box, from, note())).status, 200);
    return server.dump().notes!.length > before;
  };
  /** As the sweep does to a box nobody comes by. */
  const erased = async () => {
    server.clock.now += 100 * 86400;
    await server.sweepNow();
    assert.equal(server.dump().boxes!.length, 0);
  };
  return { server, sam, pass, other, open, passes, delivered, erased };
}

test("an old list that remakes an erased box doesn't bring them back", async () => {
  const { pass, other, open, passes, delivered, erased } = await removed();
  await open(0, [pass, other]);
  await open(1, [other], [pass]);
  await erased();
  const answer = await open(0, [pass, other]);
  assert.equal(answer.status, 200);
  const { box, ...said } = (await answer.json()) as Record<string, unknown>;
  assert.match(String(box), /^[A-Za-z0-9_-]{22}$/);
  assert.deepEqual(said, { word: "ok", cancelled: [hash(pass)] });
  assert.deepEqual(passes(), [hash(other)]);
  assert.equal(await delivered(pass), false);
  assert.equal(await delivered(other), true);
});

test("a late allow is nothing after a removal, before and after the box is erased", async () => {
  const { pass, open, passes, delivered, erased } = await removed();
  await open(0, []);
  // The removal arrives, and the allow before it never did.
  await open(1, [], [pass]);
  await open(1, [pass]);
  await open(2, [pass]);
  assert.deepEqual(passes(), []);
  assert.equal(await delivered(pass), false);
  await erased();
  await open(0, [pass]);
  assert.equal(await delivered(pass), false);
});

test("a removal counts even from a phone that's behind", async () => {
  const { pass, other, open, passes } = await removed();
  await open(0, [pass]);
  await open(1, [pass, other]);
  const behind = await open(1, [pass]);
  assert.equal(behind.status, 409);
  assert.equal((await open(1, [pass], [pass])).status, 409);
  const said = (await (await open(1, [pass])).json()) as { cancelled: string[] };
  assert.deepEqual(said.cancelled, [hash(pass)]);
  assert.deepEqual(passes(), [hash(other)]);
});

test("cancelled passes are remembered 400 days after their box, as hashes, and no more than 500", async () => {
  const { server, sam, pass, open, erased } = await removed();
  await open(0, [pass]);
  await open(1, [], [pass]);
  await erased();
  server.clock.now += 400 * 86400;
  await server.sweepNow();
  assert.deepEqual((server.dump().cancelled as { hash: string }[]).map((row) => row.hash), [hash(pass)]);
  server.clock.now += 8 * 86400;
  await server.sweepNow();
  assert.deepEqual(server.dump().cancelled, []);
  for (let n = 0; n < 7; n++) {
    await sam.signed("/open", {
      key: sam.key,
      version: n,
      passes: [],
      cancelled: Array.from({ length: 90 }, () => hash(random(32))),
    });
  }
  assert.equal(server.dump().cancelled!.length, 500);
});

test("a closed box stays closed for 400 days", async () => {
  const { server, sam, open } = await removed();
  await open(0, []);
  await sam.close();
  server.clock.now += 400 * 86400;
  await server.sweepNow();
  assert.equal((await open(0, [])).status, 410);
});

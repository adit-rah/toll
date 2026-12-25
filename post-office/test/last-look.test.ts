// Each test here states a promise and fails while the promise doesn't hold.
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { test } from "node:test";
import { note, office, phone, random } from "./office.ts";

const hash = (pass: string) => createHash("sha256").update(pass).digest("base64url");

test("someone removed can't tell by asking for the box, signing nothing", async () => {
  const server = office();
  const sam = phone(server);
  const removed = phone(server);
  const pass = random(32);
  const open = (version: number, fields: object) => sam.signed("/open", { key: sam.key, version, ...fields });
  await open(0, { passes: [hash(pass)] });
  // The number is in the address every friend writes to.
  const ask = async () => {
    const body = JSON.stringify({ box: sam.box, have: [], stamp: server.clock.now });
    return [(await removed.post("/collect", body)).status, (await removed.post("/close", body)).status];
  };
  const before = await ask();
  // Their only friend: the box is erased a week later.
  await open(1, { passes: [], cancelled: [hash(pass)] });
  server.clock.now += 8 * 86400;
  await server.sweepNow();
  assert.deepEqual(await ask(), before, "the box has gone, so nobody can write to it any more");
});

test("a note on a cancelled pass takes the server the same work as one it keeps", async () => {
  const server = office();
  const sam = phone(server);
  const noor = phone(server);
  const [good, bad] = [random(32), random(32)];
  await sam.signed("/open", { key: sam.key, version: 0, passes: [hash(good), hash(bad)] });
  await sam.signed("/open", { key: sam.key, version: 1, passes: [hash(good)], cancelled: [hash(bad)] });
  let trips = 0;
  const { prepare, batch } = server.env.DB;
  server.env.DB.prepare = (sql) => {
    const count = (one: ReturnType<typeof prepare>): ReturnType<typeof prepare> => ({
      ...one,
      bind: (...values) => {
        const bound = one.bind(...values);
        return { ...bound, first: () => (trips++, bound.first()) };
      },
    });
    return count(prepare(sql));
  };
  server.env.DB.batch = (statements) => (trips++, batch(statements));
  const work = async (pass: string) => {
    trips = 0;
    await noor.leave(sam.box, pass, note());
    return trips;
  };
  // Each trip is a wait a changed app can time, over as many notes as it likes.
  assert.equal(await work(bad), await work(good));
});

test("a removal isn't pushed out by links that were answered or ran out", async () => {
  const server = office();
  const sam = phone(server);
  const pass = random(32);
  const open = (version: number, passes: string[], cancelled: string[]) =>
    sam.signed("/open", { key: sam.key, version, passes, cancelled });
  await open(0, [hash(pass)], []);
  await open(1, [], [hash(pass)]);
  for (let n = 0; n < 6; n++) await open(n + 2, [], Array.from({ length: 90 }, () => hash(random(32))));
  // The old iPhone, months later, with its old list.
  server.clock.now += 100 * 86400;
  await server.sweepNow();
  await open(0, [hash(pass)], []);
  assert.deepEqual(JSON.parse((server.dump().boxes as { passes: string }[])[0]!.passes), []);
});

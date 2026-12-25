// One iPhone acts for a box: from any other the server changes nothing and hands nothing over.
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { test } from "node:test";
import { note, office, phone, random } from "./office.ts";

const hash = (pass: string) => createHash("sha256").update(pass).digest("base64url");
const mark = () => random(16);

async function moved() {
  const server = office();
  const sam = phone(server);
  const noor = phone(server);
  const [old, now] = [mark(), mark()];
  const [kept, gone] = [random(32), random(32)];
  const open = (holder: string | undefined, version: number, fields: object = {}) =>
    sam.signed("/open", { key: sam.key, holder, version, passes: [hash(kept), hash(gone)], ...fields });
  assert.equal((await open(old, 0, { alert: sam.alert })).status, 200);
  await open(old, 1, { passes: [hash(kept)], cancelled: [hash(gone)] });
  assert.equal((await noor.leave(sam.box, kept, note())).status, 200);
  return { server, sam, noor, old, now, kept, gone, open };
}

test("from an iPhone that doesn't hold the box nothing changes and nothing is handed over", async () => {
  const { server, sam, old, now, open } = await moved();
  const before = server.dump();
  for (const holder of [now, undefined]) {
    for (const answer of [
      await open(holder, 2, { passes: [], cancelled: [hash(random(32))] }),
      await sam.signed("/collect", { holder, have: [] }),
      await sam.signed("/close", { holder }),
    ]) {
      assert.equal(answer.status, 409);
      assert.deepEqual(await answer.json(), { box: sam.box, word: "moved" });
    }
  }
  assert.deepEqual(server.dump(), before);
  assert.equal((await sam.signed("/collect", { holder: old, have: [] })).status, 200);
});

test("only a right signature hears that a box is held elsewhere", async () => {
  const { server, sam, now } = await moved();
  const body = JSON.stringify({ box: sam.box, key: sam.key, holder: now, have: [], stamp: server.clock.now });
  for (const path of ["/open", "/collect", "/close"]) {
    assert.equal((await sam.post(path, body)).status, path === "/open" ? 400 : 403, path);
  }
});

test("moving a box takes it in one step, with its passes, what's cancelled and its waiting notes", async () => {
  const { server, sam, old, now, kept, gone, open } = await moved();
  // An old copy of the list, on the iPhone it moves to.
  const answer = await open(now, 0, { take: true });
  assert.equal(answer.status, 200);
  const said = (await answer.json()) as { passes: string[]; cancelled: string[]; version: number };
  assert.deepEqual([said.passes, said.cancelled, said.version], [[hash(kept)], [hash(gone)], 3]);
  assert.equal((server.dump().boxes as { alert: string | null }[])[0]!.alert, null, "the old phone isn't pushed to");
  assert.equal(((await (await sam.signed("/collect", { holder: now, have: [] })).json()) as { notes: [] }).notes.length, 1);
  assert.equal((await open(old, 3, { passes: [] })).status, 409);
});

test("a box erased while nobody came is still held by the same iPhone", async () => {
  const { server, old, now, open } = await moved();
  server.clock.now += 120 * 86400;
  await server.sweepNow();
  assert.equal(server.dump().boxes!.length, 0);
  assert.equal((await open(now, 0)).status, 409);
  assert.equal((await open(old, 0)).status, 200);
});

test("starting fresh closes the older box from the new iPhone, and leaves no mark", async () => {
  const { server, sam, now } = await moved();
  assert.equal((await sam.signed("/close", { holder: now, take: true })).status, 200);
  assert.deepEqual([server.dump().boxes, server.dump().holders, server.dump().cancelled], [[], [], []]);
});

test("a move names the people removed apart from the links that are over", async () => {
  const { server, now, gone, open } = await moved();
  const link = random(32);
  const day = Math.floor(server.clock.now / 86400) + 7;
  await open(mark(), 0, { take: true, spent: { [hash(link)]: day } });
  const said = (await (await open(now, 0, { take: true })).json()) as { cancelled: string[]; spent: object };
  assert.deepEqual([said.cancelled, said.spent], [[hash(gone)], { [hash(link)]: day }]);
});

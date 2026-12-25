// The phone acts only on an answer that names what happened and the box it asked about.
import assert from "node:assert/strict";
import test from "node:test";
import { office, phone, random } from "./office.ts";

test("every answer to the four calls has its word and the box asked about", async () => {
  const server = office();
  const sam = phone(server);
  const is = async (answer: Response | Promise<Response>, status: number, word: string, box = sam.box) => {
    const response = await answer;
    const said = (await response.json()) as { box: string; word: string };
    assert.deepEqual([response.status, said.word, said.box], [status, word, box]);
  };
  await is(sam.open([random(32)]), 200, "ok");
  await is(sam.signed("/collect", { have: [] }), 200, "ok");
  await is(sam.leave(sam.box, random(32)), 200, "ok");
  await is(sam.signed("/collect", { have: [], holder: undefined, stamp: 0 }), 401, "stale");
  await is(sam.post("/close", JSON.stringify({ box: sam.box, key: sam.key, stamp: server.clock.now })), 403, "refused");
  await is(sam.signed("/close", {}), 200, "closed");
  await is(sam.open(), 410, "closed");
  await is(sam.signed("/collect", { have: [] }), 404, "gone");
});

test("asking to close a box is no visit, so one that can't be closed still goes", async () => {
  const server = office();
  const sam = phone(server);
  await sam.open([random(32)], { holder: random(16) });
  const visited = () => server.dump().boxes!.map((row) => (row as { week: number }).week);
  const before = visited();
  server.clock.now += 30 * 86400;
  assert.equal((await sam.signed("/close", { holder: random(16) })).status, 409);
  assert.equal((await sam.post("/close", JSON.stringify({ box: sam.box, key: sam.key, stamp: server.clock.now }))).status, 403);
  assert.deepEqual(visited(), before);
});

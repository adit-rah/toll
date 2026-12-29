// A held note is given out when the sender's phone named, and nothing shows before.
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { test } from "node:test";
import { office, phone, random } from "./office.ts";

const hash = (pass: string) => createHash("sha256").update(pass).digest("base64url");
const midnight = 20_834 * 86400;
const at = (hour: number) => midnight + hour * 3600;

async function box() {
  const server = office(at(1));
  const person = phone(server);
  const pass = random(32);
  await person.signed("/open", { key: person.key, version: 0, passes: [hash(pass)], alert: person.alert });
  const leave = (byte: number, held?: { at: number; wake?: boolean }) =>
    person.post("/leave", JSON.stringify({ box: person.box, pass, shows: true, held: held !== undefined, ...held,
      note: Buffer.alloc(1024, byte).toString("base64") }));
  const collect = async () =>
    (await (await person.signed("/collect", { have: [] })).json()) as { notes: string[]; more: boolean };
  return { server, leave, collect };
}

test("a held note isn't there until its time, and answers as any other does", async () => {
  const { server, leave, collect } = await box();
  const empty = await collect();
  assert.equal(await (await leave(1, { at: at(12) })).text(), await (await leave(2)).text());
  assert.equal(server.pushes.length, 1);
  server.clock.now = at(12) - 1;
  const before = await collect();
  assert.equal(before.notes.length, 1);
  assert.equal(before.more, empty.more);
  server.clock.now = at(12);
  assert.equal((await collect()).notes.length, 2);
});

test("only a whole hour, at most a day ahead, and a whole minute only for one that wakes", async () => {
  const { leave } = await box();
  for (const held of [{ at: at(12) + 60 }, { at: at(48) }, { at: at(12) + 1, wake: true }]) {
    assert.equal((await leave(1, held)).status, 400);
  }
  assert.equal((await leave(2, { at: at(12) + 60, wake: true })).status, 200);
});

test("a held answer pushes once, when its time comes", async () => {
  const { server, leave } = await box();
  await leave(1, { at: at(12) + 420, wake: true });
  const minute = async () => {
    await server.worker.scheduled({ cron: "* * * * *" }, server.env, { waitUntil: () => {} });
    await new Promise((done) => setTimeout(done, 50));
  };
  await minute();
  assert.equal(server.pushes.length, 0);
  server.clock.now = at(12) + 420;
  await minute();
  await minute();
  assert.equal(server.pushes.length, 1);
});

test("held notes wait thirty days, in an order that says nothing", async () => {
  const { server, leave, collect } = await box();
  for (const byte of [1, 2, 3, 4, 5, 6]) await leave(byte, { at: at(12) });
  assert.ok(server.dump().notes!.every((row) => row.seq === 0));
  server.clock.now = at(29 * 24);
  const names = (await collect()).notes.map((note) => createHash("sha256").update(Buffer.from(note, "base64")).digest("base64url"));
  assert.equal(names.length, 6);
  assert.deepEqual(names, [...names].sort());
});

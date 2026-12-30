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
  const leave = (byte: number, held?: { at: number }) =>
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

test("only a whole minute at most a day ahead, and the time is said when it isn't", async () => {
  const { leave } = await box();
  for (const held of [{ at: at(12) + 1 }, { at: at(48) }]) {
    const answer = await leave(1, held);
    assert.equal(answer.status, 401);
    assert.equal(((await answer.json()) as { now: number }).now, at(1));
  }
  assert.equal((await leave(2, { at: at(12) + 60 })).status, 200);
});

test("an 18:00 that has passed on the way means the next one", async () => {
  const { server, leave, collect } = await box();
  server.clock.now = at(18);
  await leave(1, { at: at(18) });
  assert.equal((await collect()).notes.length, 0);
  server.clock.now = at(42);
  assert.equal((await collect()).notes.length, 1);
});

test("every held note pushes once, when its time comes", async () => {
  const { server, leave } = await box();
  await leave(1, { at: at(12) + 420 });
  await leave(2, { at: at(18) });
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
  server.clock.now = at(18);
  await minute();
  assert.equal(server.pushes.length, 2);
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

test("a minute's run that overlaps the last one pushes nothing twice", async () => {
  const { server, leave } = await box();
  await leave(1, { at: at(12) });
  await leave(2, { at: at(12) });
  server.clock.now = at(12);
  const run = () => server.worker.scheduled({ cron: "* * * * *" }, server.env, { waitUntil: () => {} });
  await Promise.all([run(), run()]);
  await new Promise((done) => setTimeout(done, 50));
  assert.equal(server.pushes.length, 2);
});

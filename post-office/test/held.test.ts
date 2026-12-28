// A held note is given out at noon or six in the evening by the owner's clock, and nothing shows before.
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { test } from "node:test";
import { office, phone, random } from "./office.ts";

const hash = (pass: string) => createHash("sha256").update(pass).digest("base64url");
const midnight = 20_834 * 86400;
const at = (hour: number) => midnight + hour * 3600;

async function box(zone: number) {
  const server = office(at(1));
  const person = phone(server);
  const pass = random(32);
  await person.signed("/open", { key: person.key, version: 0, passes: [hash(pass)], alert: person.alert, zone });
  const leave = (byte: number, held?: boolean) =>
    person.post("/leave", JSON.stringify({ box: person.box, pass, shows: true, held,
      note: Buffer.alloc(1024, byte).toString("base64") }));
  const collect = async () =>
    (await (await person.signed("/collect", { have: [] })).json()) as { notes: string[]; more: boolean };
  return { server, person, pass, leave, collect };
}

test("a held note waits for the next fixed hour of the owner's clock, and nothing says it's there", async () => {
  const { server, leave, collect } = await box(-300);
  const empty = await collect();
  server.clock.now = at(7);  // 2 am there
  assert.equal(await (await leave(1, true)).text(), await (await leave(2)).text());
  assert.equal(server.pushes.length, 1);
  assert.equal((await collect()).notes.length, 1);
  server.clock.now = at(17) - 1;  // just before noon there
  const before = await collect();
  assert.equal(before.notes.length, 1);
  assert.equal(before.more, empty.more);
  server.clock.now = at(17);
  assert.equal((await collect()).notes.length, 2);
});

test("held notes come in an order that says nothing, and only noon and six", async () => {
  const hours: number[] = [];
  for (const left of [1, 11, 13, 19]) {
    const { server, leave, collect } = await box(0);
    server.clock.now = at(left);
    await leave(1, true);
    while (!(await collect()).notes.length) server.clock.now += 3600;
    hours.push((server.clock.now - midnight) / 3600);
  }
  assert.deepEqual(hours, [12, 12, 18, 36]);
  const { server, leave, collect } = await box(0);
  for (const byte of [1, 2, 3, 4, 5, 6]) await leave(byte, true);
  assert.ok(server.dump().notes!.every((row) => row.seq === 0));
  server.clock.now = at(12);
  const names = (await collect()).notes.map((note) => createHash("sha256").update(Buffer.from(note, "base64")).digest("base64url"));
  assert.deepEqual(names, [...names].sort());
});

test("a newly said clock doesn't move an hour until the next day", async () => {
  const { server, person, leave, collect } = await box(0);
  server.clock.now = at(9);
  await person.signed("/open", { key: person.key, version: 1, zone: 180 });
  await leave(1, true);
  server.clock.now = at(9.5);
  assert.equal((await collect()).notes.length, 0);
  server.clock.now = at(12);
  assert.equal((await collect()).notes.length, 1);
});

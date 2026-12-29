// What the storage says without being asked.
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { test } from "node:test";
import { office, phone, random } from "./office.ts";

const hash = (pass: string) => createHash("sha256").update(pass).digest("base64url");

test("cancelled passes don't keep the order they were cancelled in, across boxes", async () => {
  const server = office();
  for (const person of [phone(server), phone(server)]) {
    const pass = hash(random(32));
    const fields = { key: person.key };
    await person.signed("/open", { ...fields, version: 0, passes: [pass] });
    await person.signed("/open", { ...fields, version: 1, passes: [], cancelled: [pass] });
  }
  assert.equal(server.dump().cancelled!.length, 2);
  // A table with a hidden row number numbers its rows as they come.
  await assert.rejects(async () => server.env.DB.prepare("SELECT rowid FROM cancelled").all(), /no such column/);
});

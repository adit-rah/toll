// A waiting link's pass stops on its own day, though its owner's phone never comes back.
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { test } from "node:test";
import { office, phone, random } from "./office.ts";

const hash = (pass: string) => createHash("sha256").update(pass).digest("base64url");
const note = () => Buffer.alloc(1024, random(32)).toString("base64");

test("a link's pass ends with the link, and works again once it's a friend's", async () => {
  const server = office();
  const person = phone(server);
  const pass = random(32);
  const fields = { key: person.key, passes: [hash(pass)] };
  const today = () => Math.floor(server.clock.now / 86400);
  await person.signed("/open", { ...fields, version: 0, until: { [hash(pass)]: today() + 1 } });
  const leave = () => server.send(new Request("https://post.invalid/leave", { method: "POST", body: JSON.stringify({ box: person.box, pass, note: note(), shows: false }) }));
  await leave();
  assert.equal(server.dump().notes!.length, 1);
  server.clock.now += 86400;
  await leave();
  assert.equal(server.dump().notes!.length, 1);
  await person.signed("/open", { ...fields, version: 1, until: {} });
  await leave();
  assert.equal(server.dump().notes!.length, 2);
});

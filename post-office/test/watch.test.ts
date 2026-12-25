import assert from "node:assert/strict";
import { test } from "node:test";
import { watch, type WatchEnv } from "../src/watch.ts";
import { office, phone, random } from "./office.ts";

function watched(server: ReturnType<typeof office>, extra: Partial<WatchEnv> = {}) {
  const mail: { to: string; from: string; subject: string; text: string }[] = [];
  const state = { reachable: true };
  const env: WatchEnv = {
    DB: server.env.DB,
    EMAIL: { send: async (one) => void mail.push(one) },
    ALARM_TO: "someone@example.invalid",
    ALARM_FROM: "watch@example.invalid",
    SERVER: "https://post.invalid",
    ...extra,
  };
  const look = () =>
    watch(env, {
      now: () => server.clock.now,
      fetch: async (url, init) => {
        if (!state.reachable) throw new Error("unreachable");
        return server.send(new Request(url, init));
      },
    });
  return { mail, state, env, look, subjects: () => mail.map((one) => one.subject) };
}

test("past the day's ceiling every call is turned away, and none of it is done", async () => {
  const server = office();
  server.env.MOST_CALLS = "2";
  const sam = phone(server);
  assert.equal((await sam.open()).status, 200);
  assert.equal((await sam.signed("/collect", { have: [] })).status, 200);
  const before = JSON.stringify(server.dump());
  const turned = await sam.close();
  assert.equal(turned.status, 429);
  assert.equal(await turned.text(), "");
  assert.equal((await sam.leave(sam.box, random(32))).status, 429);
  assert.equal(JSON.stringify(server.dump()), before);
  // The next day it serves again.
  server.clock.now += 86400;
  assert.equal((await sam.signed("/collect", { have: [] })).status, 200);
});

test("with the ceiling at nothing every call is turned away", async () => {
  const server = office();
  server.env.MOST_CALLS = "0";
  assert.equal((await phone(server).open()).status, 429);
});

test("a server that's well sends nothing", async () => {
  const server = office();
  const one = watched(server);
  await phone(server).open();
  await one.look();
  assert.deepEqual(one.mail, []);
});

test("one that's down is said at once, then every 6 hours while it lasts", async () => {
  const server = office();
  const one = watched(server);
  one.state.reachable = false;
  await one.look();
  server.clock.now += 900;
  await one.look();
  assert.deepEqual(one.subjects(), ["post office: down"]);
  server.clock.now += 6 * 3600;
  await one.look();
  assert.equal(one.mail.length, 2);
});

test("a database that can't be used is said, through the check and the counts", async () => {
  const server = office();
  const one = watched(server);
  const real = server.env.DB;
  const broken = () => {
    throw new Error("no database");
  };
  server.env.DB = { prepare: broken, batch: broken };
  one.env.DB = server.env.DB;
  server.clock.now -= server.clock.now % 3600;
  await one.look();
  assert.deepEqual(one.subjects(), ["post office: down", "post office: database"]);
  server.clock.now += 1800;
  await one.look();
  assert.equal(one.mail.length, 2, "once an hour when nothing can be noted");
  server.env.DB = real;
});

test("half the ceiling, then the ceiling, then turning most calls away", async () => {
  const server = office();
  server.env.MOST_CALLS = "40";
  const one = watched(server, { MOST_CALLS: "40" });
  const sam = phone(server);
  for (let i = 0; i < 20; i++) await sam.open();
  await one.look();
  assert.ok(one.subjects().includes("post office: half"));
  for (let i = 0; i < 30; i++) await sam.open();
  await one.look();
  assert.ok(one.subjects().includes("post office: full"));

  const other = office();
  const two = watched(other);
  for (let i = 0; i < 12; i++) await phone(other).post("/collect", "{}");
  await two.look();
  assert.deepEqual(two.subjects(), ["post office: turning"]);
  assert.equal(two.mail[0]!.text, "12 of the last 12 calls were turned away.");
});

test("an alarm holds numbers and nothing about a box or a phone", async () => {
  const server = office();
  server.env.MOST_CALLS = "1";
  const one = watched(server, { MOST_CALLS: "1" });
  const sam = phone(server);
  await sam.open();
  one.state.reachable = false;
  await one.look();
  const said = one.mail.map((mail) => mail.subject + mail.text).join("\n");
  assert.ok(one.mail.length > 1);
  for (const secret of [sam.box, sam.key, sam.alert, sam.widget]) assert.ok(!said.includes(secret));
});

test("the check says only that the server is up", async () => {
  const server = office();
  const response = await server.send(new Request("https://post.invalid/up"));
  assert.equal(response.status, 200);
  assert.equal(await response.text(), "up");
});

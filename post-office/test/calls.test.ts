import assert from "node:assert/strict";
import { generateKeyPairSync, verify } from "node:crypto";
import { test } from "node:test";
import { note, office, phone, random } from "./office.ts";

async function friends() {
  const server = office();
  const sam = phone(server);
  const noor = phone(server);
  const toSam = random(32);
  const toNoor = random(32);
  const { createHash } = await import("node:crypto");
  const hash = (pass: string) => createHash("sha256").update(pass).digest("base64url");
  assert.equal((await sam.open([hash(toSam)])).status, 200);
  assert.equal((await noor.open([hash(toNoor)])).status, 200);
  return { server, sam, noor, toSam, toNoor, hash };
}

test("a note is handed over until its owner says it has it, then erased", async () => {
  const { server, sam, noor, toSam } = await friends();
  const [first, second] = [note(), note()];
  assert.equal((await noor.leave(sam.box, toSam, first)).status, 200);
  assert.deepEqual(await sam.collect(), [first]);
  assert.deepEqual(await sam.collect(), [first], "an answer lost on the way loses nothing");
  await noor.leave(sam.box, toSam, second);
  assert.deepEqual(await sam.collect([first]), [second]);
  assert.deepEqual(await sam.collect([first, second]), []);
  assert.deepEqual(server.dump().notes, []);
});

test("nobody erases another box's notes, and only so many come at once", async () => {
  const { server, sam, noor, toSam, hash } = await friends();
  const sealed = note();
  await noor.leave(sam.box, toSam, sealed);
  await noor.collect([sealed]);
  assert.equal(server.dump().notes!.length, 1);
  const more = Array.from({ length: 8 }, () => random(32));
  await sam.open([toSam, ...more].map(hash));
  const all = [sealed];
  for (const pass of more) {
    for (let n = 0; n < 12; n++) {
      all.push(note());
      await noor.leave(sam.box, pass, all.at(-1)!);
    }
  }
  const answer = await (await sam.signed("/collect", { have: [] })).json();
  assert.equal((answer as { more: boolean }).more, true);
  const first = (await sam.collect()) as string[];
  assert.deepEqual(first, all.slice(0, 90));
  assert.deepEqual(await sam.collect(first), all.slice(90));
  assert.deepEqual(await sam.collect(all.slice(90)), []);
  assert.equal((await sam.signed("/collect", { have: Array(91).fill("a".repeat(43)) })).status, 400);
  assert.equal((await sam.signed("/collect", { have: ["short"] })).status, 400);
});

test("without a pass, or with a cancelled one, a note is dropped and the sender hears nothing of it", async () => {
  const { server, sam, noor, toSam, toNoor, hash } = await friends();
  const leave = async (pass: string) => (await noor.leave(sam.box, pass)).status;
  assert.equal(await leave(random(32)), 200);
  assert.equal(await leave(toNoor), 200);
  assert.equal(await leave(hash(toSam)), 200, "the stored hash is no pass");
  await sam.open([]);
  assert.equal(await leave(toSam), 200);
  assert.deepEqual(server.dump().notes, []);
  assert.deepEqual(server.pushes, []);
});

test("only the owner opens, empties or closes a box", async () => {
  const { server, sam, noor, toSam } = await friends();
  const other = generateKeyPairSync("ed25519").privateKey;
  await noor.leave(sam.box, toSam);
  const before = server.dump();
  for (const path of ["/open", "/collect", "/close"]) {
    const fields = { box: sam.box, key: sam.key, passes: [], have: [], version: 9 };
    assert.equal((await noor.signed(path, fields, other)).status, 403, path);
    assert.equal((await noor.signed(path, fields)).status, 403, path);
    assert.equal((await noor.post(path, JSON.stringify({ ...fields, stamp: server.clock.now }))).status, 403, path);
  }
  // Nor can a box be taken over with a new key.
  assert.equal((await noor.signed("/open", { box: sam.box, key: noor.key, passes: [], version: 9 })).status, 403);
  assert.deepEqual(server.dump(), before);
});

test("a signed call is no use later, or for another call", async () => {
  const { server, sam } = await friends();
  const stale = await sam.signed("/collect", { stamp: server.clock.now - 301, have: [] });
  assert.equal(stale.status, 401);
  assert.deepEqual(await stale.json(), { box: sam.box, word: "stale", now: server.clock.now });
  const body = JSON.stringify({ box: sam.box, stamp: server.clock.now });
  const { sign } = await import("node:crypto");
  const keys = generateKeyPairSync("ed25519");
  const signature = sign(null, Buffer.from(`/collect\n${body}`), keys.privateKey).toString("base64");
  assert.equal((await sam.post("/close", body, signature)).status, 403);
});

test("12 notes an hour and 20 a day for each pass, with no fresh start at midnight", async () => {
  const { server, sam, noor, toSam } = await friends();
  server.clock.now = 1_800_000_000 - (1_800_000_000 % 86400) + 86400 - 60;
  const send = async (times: number) => {
    for (let n = 0; n < times; n++) assert.equal((await noor.leave(sam.box, toSam, note(), true)).status, 200);
    return server.pushes.length;
  };
  assert.equal(await send(30), 12);
  server.clock.now += 120;
  assert.equal(await send(30), 12, "midnight starts nothing again");
  server.clock.now += 2 * 3600;
  assert.equal(await send(30), 20);
  server.clock.now += 20 * 3600;
  assert.equal(await send(30), 20);
  // A day and an hour after the first twelve, there's room for twelve again.
  server.clock.now += 3 * 3600;
  assert.equal(await send(30), 32);
});

test("the same note sent again is kept once and pushed once", async () => {
  const { server, sam, noor, toSam } = await friends();
  const sealed = note();
  await noor.leave(sam.box, toSam, sealed, true);
  await noor.leave(sam.box, toSam, sealed, true);
  assert.equal(server.pushes.length, 1);
  assert.deepEqual(await sam.collect(), [sealed]);
});

test("the sender hears the same whether or not the friend has collected", async () => {
  const { sam, noor, toSam } = await friends();
  const answer = async () => {
    const response = await noor.leave(sam.box, toSam);
    return [response.status, await response.text(), [...response.headers]];
  };
  const unread = await answer();
  await sam.collect();
  assert.deepEqual(await answer(), unread);
  assert.deepEqual(await answer(), unread);
});

test("every note is 1,024 bytes", async () => {
  const { sam, noor, toSam } = await friends();
  for (const sealed of [Buffer.alloc(1023), Buffer.alloc(1025), Buffer.alloc(0)]) {
    assert.equal((await noor.leave(sam.box, toSam, sealed.toString("base64"))).status, 400);
  }
  assert.equal((await noor.leave(sam.box, toSam, "not base64!")).status, 400);
  for (const body of ["", "nonsense", "null", "[]", "x".repeat(9000)]) {
    assert.equal((await noor.post("/leave", body)).status, 400);
  }
});

test("a note is gone within 48 hours, and its end doesn't say when it came", async () => {
  const { server, sam, noor, toSam } = await friends();
  await noor.leave(sam.box, toSam);
  const [row] = server.dump().notes as { expires: number }[];
  assert.equal(row!.expires % (6 * 3600), 0);
  assert.ok(row!.expires <= server.clock.now + 48 * 3600);
  assert.ok(row!.expires > server.clock.now + 42 * 3600);
  server.clock.now = row!.expires;
  assert.deepEqual(await sam.collect(), [], "an ended note isn't handed over");
  await noor.leave(sam.box, toSam);
  server.clock.now += 48 * 3600;
  await server.sweepNow();
  assert.deepEqual(server.dump().notes, []);
  assert.deepEqual(server.dump().counts, []);
});

test("a box nobody opens for 90 days is erased, and no sooner", async () => {
  const { server, sam, noor } = await friends();
  const start = server.clock.now;
  server.clock.now = start + 89 * 86400;
  await noor.collect();
  server.clock.now = start + 90 * 86400;
  await server.sweepNow();
  assert.equal(server.dump().boxes!.length, 2);
  server.clock.now = start + 98 * 86400;
  await server.sweepNow();
  assert.deepEqual(server.dump().boxes!.map((box) => (box as { number: string }).number), [noor.box]);
  assert.equal(await sam.collect(), 404);
});

test("a box nobody has a pass for goes after 7 days", async () => {
  const { server, sam, noor, toSam, hash } = await friends();
  await noor.open([]);
  server.clock.now += 6 * 86400;
  await server.sweepNow();
  assert.equal(server.dump().boxes!.length, 2);
  server.clock.now += 86400;
  await server.sweepNow();
  assert.deepEqual(server.dump().boxes!.map((box) => (box as { number: string }).number), [sam.box]);
  assert.equal((server.dump().boxes![0] as { passes: string }).passes, JSON.stringify([hash(toSam)]));
});

test("new boxes are limited by address and by total size, and open ones carry on", async () => {
  const server = office();
  const from = (address: string, one = phone(server)) => {
    const send = server.send;
    server.send = (request) => (request.headers.set("cf-connecting-ip", address), send(request));
    return one.open().finally(() => (server.send = send));
  };
  const first = phone(server);
  assert.equal((await from("192.0.2.1", first)).status, 200);
  for (let n = 1; n < 10; n++) assert.equal((await from("192.0.2.1")).status, 200);
  assert.equal((await from("192.0.2.1")).status, 429);
  assert.equal((await from("192.0.2.2")).status, 200);
  assert.equal((await from("192.0.2.1", first)).status, 200, "a box that's open isn't new");
  assert.ok(!JSON.stringify(server.dump()).includes("192.0.2"));
  server.env.MOST_BOXES = String(server.dump().boxes!.length);
  assert.equal((await from("192.0.2.3")).status, 429);
  assert.equal((await first.open()).status, 200);
});

test("closing a box erases everything about it", async () => {
  const { server, sam, noor, toSam, toNoor } = await friends();
  await noor.leave(sam.box, toSam);
  await sam.leave(noor.box, toNoor);
  assert.equal((await sam.close()).status, 200);
  const left = JSON.stringify(server.dump());
  for (const mine of [sam.box, sam.key, sam.alert, sam.widget]) assert.ok(!left.includes(mine));
  assert.equal((await noor.leave(sam.box, toSam)).status, 200, "the sender can't tell it closed");
  assert.equal((await sam.close()).status, 200, "closing twice is fine");
  // What Sam had sent stays with Noor: it's Noor's mail.
  assert.equal(((await noor.collect()) as string[]).length, 1);
});

test("Apple is told where, the kind of push and the sealed note, and nothing else", async () => {
  const { server, sam, noor, toSam } = await friends();
  const sealed = note();
  await noor.leave(sam.box, toSam, sealed, true);
  await noor.leave(sam.box, toSam);
  const [alert, widget] = server.pushes;
  assert.equal(alert!.url, `https://apple.invalid/3/device/${sam.alert}`);
  assert.equal(alert!.headers["apns-push-type"], "alert");
  assert.equal(alert!.headers["apns-topic"], "example.app");
  assert.deepEqual(JSON.parse(alert!.body), {
    aps: { alert: { "loc-key": "FRIEND_NOTE" }, "mutable-content": 1 },
    n: sealed,
  });
  assert.equal(widget!.url, `https://apple.invalid/3/device/${sam.widget}`);
  assert.equal(widget!.headers["apns-push-type"], "widgets");
  assert.equal(widget!.headers["apns-topic"], "example.app.push-type.widgets");
  assert.deepEqual(JSON.parse(widget!.body), { aps: { "content-changed": true } });

  const [header, claims, signature] = alert!.headers.authorization!.slice("bearer ".length).split(".");
  assert.deepEqual(JSON.parse(Buffer.from(header!, "base64url").toString()), { alg: "ES256", kid: "KEYID12345" });
  assert.equal(JSON.parse(Buffer.from(claims!, "base64url").toString()).iss, "TEAMID1234");
  const key = { key: server.appleKey, dsaEncoding: "ieee-p1363" as const };
  assert.ok(verify("sha256", Buffer.from(`${header}.${claims}`), key, Buffer.from(signature!, "base64url")));
});

test("an address Apple says is gone is forgotten, and Apple failing loses no note", async () => {
  const { server, sam, noor, toSam } = await friends();
  server.apple.status = 410;
  await noor.leave(sam.box, toSam, note(), true);
  const rows = server.dump().boxes as { number: string; alert: string | null; widget: string | null }[];
  const row = rows.find((one) => one.number === sam.box);
  assert.equal(row!.alert, null);
  assert.equal(row!.widget, sam.widget);
  server.apple.status = 503;
  assert.equal((await noor.leave(sam.box, toSam)).status, 200);
  assert.equal(((await sam.collect()) as string[]).length, 2);
});

test("no other call, and nothing answers a browser", async () => {
  const server = office();
  for (const [method, path] of [["GET", "/open"], ["POST", "/"], ["POST", "/boxes"], ["DELETE", "/close"]]) {
    const response = await server.send(new Request(`https://post.invalid${path}`, { method: method! }));
    assert.equal(response.status, 404);
  }
});

test("an /open for a box that has changed since does nothing and says what's there", async () => {
  const { server, sam, toSam, hash } = await friends();
  const [one, two] = [random(32), random(32)];
  assert.equal((await sam.signed("/open", { key: sam.key, version: 2, passes: [hash(toSam), one] })).status, 200);
  const before = server.dump();
  for (const version of [0, 2, 4]) {
    const response = await sam.signed("/open", { key: sam.key, version, passes: [two] });
    assert.equal(response.status, 409);
    assert.deepEqual(await response.json(), { box: sam.box, word: "changed", version: 3, passes: [hash(toSam), one].sort() });
  }
  assert.deepEqual(server.dump(), before);
});

// Each test here states a promise and fails while the promise doesn't hold.
import assert from "node:assert/strict";
import { createHash, generateKeyPairSync, sign } from "node:crypto";
import { test } from "node:test";
import { note, office, phone, random } from "./office.ts";

const hash = (pass: string) => createHash("sha256").update(pass).digest("base64url");

async function samAndNoor() {
  const server = office();
  const sam = phone(server);
  const noor = phone(server);
  const pass = random(32);
  await sam.open([hash(pass)]);
  return { server, sam, noor, pass };
}

/** Holds the next statement that starts with these words until `go` is called. */
function hold(server: ReturnType<typeof office>, words: string) {
  const db = server.env.DB;
  let reached = () => {};
  let go = () => {};
  const waiting = new Promise<void>((done) => (reached = done));
  const gate = new Promise<void>((done) => (go = done));
  let held = false;
  const prepare = db.prepare;
  db.prepare = (sql) => {
    const real = prepare(sql);
    if (held || !sql.trimStart().startsWith(words)) return real;
    held = true;
    const wait = async () => (reached(), await gate);
    return {
      bind: (...values) => {
        const bound = real.bind(...values);
        return {
          bind: bound.bind,
          first: async () => (await wait(), bound.first()),
          all: async () => (await wait(), bound.all()),
          run: async () => (await wait(), bound.run()),
        };
      },
      first: real.first,
      all: real.all,
      run: real.run,
    };
  };
  return { waiting, go };
}

// MARK: can a friend tell someone is awake?

test("a friend sending the same note again can't tell the moment it was collected", async () => {
  const { sam, noor, pass } = await samAndNoor();
  const probe = note();
  for (let n = 0; n < 30; n++) await noor.leave(sam.box, pass, n ? note() : probe);
  // Out of notes for the day. The probe costs nothing, so it can be sent every minute.
  const asleep = (await noor.leave(sam.box, pass, probe)).status;
  assert.equal((await noor.leave(sam.box, pass, probe)).status, asleep);
  await sam.collect();
  const opened = (await noor.leave(sam.box, pass, probe)).status;
  assert.equal(opened, asleep, `answered ${asleep} until Sam opened the app, then ${opened}`);
});

// MARK: cancelling, closing and taking over

test("a slow copy of an earlier /open doesn't bring back a cancelled pass", async () => {
  const { server, sam, noor, pass } = await samAndNoor();
  const keys = generateKeyPairSync("ed25519");
  const box = random(16);
  const key = keys.publicKey.export({ format: "jwk" }).x!;
  const say = (passes: string[]) => {
    const body = JSON.stringify({ box, key, passes, stamp: server.clock.now });
    const signature = sign(null, Buffer.from(`/open\n${body}`), keys.privateKey).toString("base64");
    return () => sam.post("/open", body, signature);
  };
  const first = say([hash(pass)]);
  await first();
  server.clock.now += 5;
  await say([])();
  assert.equal((await noor.leave(box, pass)).status, 403);
  // The phone gave up on `first` after 10 seconds and sent it again. The first try lands now.
  await first();
  assert.equal((await noor.leave(box, pass)).status, 403, "the cancelled pass works again");
});

test("a slow copy of an earlier /open doesn't open a closed box again", async () => {
  const server = office();
  const sam = phone(server);
  const keys = generateKeyPairSync("ed25519");
  const key = keys.publicKey.export({ format: "jwk" }).x!;
  const box = random(16);
  const signed = (path: string, fields: object) => {
    const body = JSON.stringify({ box, stamp: server.clock.now, ...fields });
    const signature = sign(null, Buffer.from(`${path}\n${body}`), keys.privateKey).toString("base64");
    return () => sam.post(path, body, signature);
  };
  const open = signed("/open", { key, alert: sam.alert, passes: [] });
  await open();
  server.clock.now += 5;
  await signed("/close", {})();
  assert.deepEqual(server.dump().boxes, []);
  await open();
  assert.equal(server.dump().boxes!.length, 0, "the box is back, with Apple's address, and its key is gone from the phone");
});

test("a friend can't take the number of a box erased after 90 days", async () => {
  const { server, sam, noor, pass } = await samAndNoor();
  server.clock.now += 98 * 86400;
  await server.sweepNow();
  // Every friend knows the number: it's in the address they write to.
  await noor.signed("/open", { box: sam.box, key: noor.key, passes: [] });
  assert.equal((await sam.open([hash(pass)])).status, 204, "Sam is back and can never open Sam's own box");
});

test("two phones opening one number at once: the loser changes nothing", async () => {
  const server = office();
  const sam = phone(server);
  const noor = phone(server);
  const friend = random(32);
  const held = hold(server, "SELECT key, alert, widget FROM boxes");
  const theft = noor.signed("/open", { box: sam.box, key: noor.key, passes: [hash(random(32))] });
  await held.waiting;
  // Noor's look at the box is done before Sam's box is there, and Noor's writing comes after.
  const real = server.env.DB.batch;
  let first = true;
  server.env.DB.batch = async (statements) => {
    if (first) {
      first = false;
      await sam.open([hash(friend)]);
    }
    return real(statements);
  };
  held.go();
  const answer = (await theft).status;
  assert.equal((server.dump().boxes as { key: string }[])[0]!.key, sam.key);
  assert.equal((await noor.leave(sam.box, friend)).status, 204, `Noor was answered ${answer}; Sam's friends are shut out`);
});

test("closing leaves nothing, even with a note on its way in", async () => {
  const { server, sam, noor, pass } = await samAndNoor();
  const held = hold(server, "INSERT INTO counts");
  const leaving = noor.leave(sam.box, pass);
  await held.waiting;
  await sam.close();
  held.go();
  await leaving;
  assert.ok(!JSON.stringify(server.dump()).includes(sam.box), "the box's number and a pass are still kept");
});

test("a note already past the check when its pass is cancelled isn't kept", async () => {
  const { server, sam, noor, pass } = await samAndNoor();
  const held = hold(server, "INSERT INTO counts");
  const leaving = noor.leave(sam.box, pass);
  await held.waiting;
  await sam.open([]);
  held.go();
  await leaving;
  assert.equal(server.dump().notes!.length, 0);
});

// MARK: lost and doubled

test("notes are handed over in the order they came", async () => {
  const { sam, noor, pass } = await samAndNoor();
  const sent = Array.from({ length: 8 }, () => note());
  for (const one of sent) await noor.leave(sam.box, pass, one);
  assert.deepEqual(await sam.collect(), sent);
});

test("a note is refused unless every phone can read its base64", async () => {
  const { sam, noor, pass } = await samAndNoor();
  // 1,024 bytes without the closing `==`. Swift's `Data` refuses it, and the whole answer with it.
  const odd = note().replace(/=+$/, "");
  assert.equal((await noor.leave(sam.box, pass, odd)).status, 400);
});

test("the same note sent twice at once wakes the phone once", async () => {
  const { server, sam, noor, pass } = await samAndNoor();
  const sealed = note();
  // The phone gives up after 10 seconds and tries again while the first is still being kept.
  const held = hold(server, "INSERT INTO counts");
  const slow = noor.leave(sam.box, pass, sealed, true);
  await held.waiting;
  await noor.leave(sam.box, pass, sealed, true);
  held.go();
  await slow;
  assert.equal(server.pushes.length, 1);
});

test("a note sent again after its answer was lost notifies once, though it was collected between", async () => {
  const { server, sam, noor, pass } = await samAndNoor();
  const sealed = note();
  await noor.leave(sam.box, pass, sealed, true);
  await sam.collect();
  await noor.leave(sam.box, pass, sealed, true);
  assert.equal(server.pushes.length, 1);
});

// MARK: what's kept, and odd input

test("nothing kept says in what order boxes were last opened", async () => {
  const server = office();
  const rows = async (table: string) => {
    try {
      const all = await server.env.DB.prepare(`SELECT rowid AS at, * FROM ${table} ORDER BY rowid`).all<{ box: string }>();
      return all.results.map((row) => row.box);
    } catch {
      return []; // No hidden row number, no order.
    }
  };
  const others = Array.from({ length: 20 }, () => phone(server));
  for (const one of others) await one.open([hash(random(32))]);
  const oldest = others[0]!;
  await oldest.open([hash(random(32))]);
  const order = await rows("passes");
  assert.notEqual(order.at(-1), oldest.box, "SQLite's rowid puts whoever opened last at the end");
});

test("a huge request isn't read to its end", async () => {
  const server = office();
  let read = 0;
  const body = new ReadableStream({
    pull(controller) {
      read += 65536;
      if (read > 32 * 1024 * 1024) controller.close();
      else controller.enqueue(new Uint8Array(65536).fill(120));
    },
  });
  // Sent in chunks, so there's no content-length to look at.
  const request = new Request("https://post.invalid/leave", { method: "POST", body, duplex: "half" } as RequestInit);
  assert.equal((await server.send(request)).status, 400);
  assert.ok(read < 1024 * 1024, `${read} bytes were read`);
});

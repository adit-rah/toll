// Each test here states a promise and fails while the promise doesn't hold.
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { test } from "node:test";
import { note, office, phone, random, token } from "./office.ts";

const hash = (pass: string) => createHash("sha256").update(pass).digest("base64url");

test("Apple saying an old address is gone doesn't erase the new one", async () => {
  const server = office();
  const sam = phone(server);
  const noor = phone(server);
  const pass = random(32);
  await sam.open([hash(pass)]);
  const fresh = token();
  // While Apple is being asked about the old address, Sam's phone says its new one.
  let told = false;
  const send = server.send;
  const aside = (request: Request) => server.worker.fetch(request, server.env, { waitUntil: () => {} });
  const ready = server.env.DB.prepare;
  server.apple.status = 410;
  server.env.DB.prepare = (sql) => {
    if (sql.startsWith("UPDATE boxes SET alert = NULL") && !told) {
      told = true;
      const real = ready(sql);
      return {
        ...real,
        bind: (...values) => ({
          ...real,
          run: async () => {
            server.send = aside;
            assert.equal((await sam.open([hash(pass)], { alert: fresh })).status, 204);
            server.send = send;
            return real.bind(...values).run();
          },
        }),
      };
    }
    return ready(sql);
  };
  await noor.leave(sam.box, pass, note(), true);
  assert.ok(told);
  const row = (server.dump().boxes as { number: string; alert: string }[]).find((one) => one.number === sam.box);
  // The phone thinks the server has it, so it never says it again.
  assert.equal(row!.alert, fresh, "no notification reaches Sam until Apple changes the address again");
});

test("the hourly sweep keeps up however many boxes are left behind", async () => {
  const server = office();
  for (let n = 0; n < 1100; n++) {
    await server.env.DB.prepare(
      "INSERT INTO boxes (number, key, passes, version, week) VALUES (?, 'k', '[]', 1, 0)",
    ).bind(String(n)).run();
  }
  let trips = 0;
  const real = server.env.DB.batch;
  server.env.DB.batch = (statements) => (trips++, real(statements));
  await server.sweepNow();
  assert.equal(server.dump().boxes!.length, 0);
  // Cloudflare stops one run of a Worker after 1,000 database calls. Whoever opens more boxes than
  // that an hour fills the database for good.
  assert.ok(trips < 100, `${trips} trips to the database for 1,100 boxes`);
});

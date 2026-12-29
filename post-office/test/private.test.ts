import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { readFileSync, readdirSync } from "node:fs";
import { test } from "node:test";
import { note, office, phone, random } from "./office.ts";

test("the server's code writes no log line", () => {
  const folder = new URL("../src/", import.meta.url);
  for (const file of readdirSync(folder)) {
    assert.doesNotMatch(readFileSync(new URL(file, folder), "utf8"), /console\.|process\./, file);
  }
  assert.match(readFileSync(new URL("../wrangler.toml", import.meta.url), "utf8"), /\[observability\]\nenabled = false/);
});

test("nothing kept or logged ties a sender to a note", async (t) => {
  const server = office();
  const said: unknown[] = [];
  for (const name of ["log", "info", "warn", "error", "debug"] as const) t.mock.method(console, name, (...parts: unknown[]) => said.push(parts));
  const sam = phone(server);
  const noor = phone(server);
  const pass = random(32);
  await sam.open([createHash("sha256").update(pass).digest("base64url")]);
  await noor.open([]);
  const kept: string[] = [];
  const keep = () => kept.push(JSON.stringify(server.dump()));
  keep();
  await noor.leave(sam.box, pass, note(), true);
  keep();
  await noor.leave(sam.box, random(32));
  await noor.post("/leave", `{"box":"${sam.box}"`);
  server.apple.status = 500;
  await noor.leave(sam.box, pass);
  keep();
  await sam.collect();
  keep();

  assert.deepEqual(said, []);
  for (const snapshot of kept) {
    const rows = JSON.parse(snapshot) as Record<string, Record<string, unknown>[]>;
    // Noor appears in Noor's own box and nowhere else.
    for (const [table, list] of Object.entries(rows)) {
      for (const row of list) {
        const text = JSON.stringify(row);
        const theirs = [noor.box, noor.key, noor.alert, noor.widget].some((mine) => text.includes(mine));
        assert.ok(!theirs || (table === "boxes" && row.number === noor.box), text);
      }
    }
    assert.ok(!snapshot.includes(pass), "only the pass's hash is kept");
    // A waiting note is its box, its bytes and when it ends. Not the pass that brought it.
    for (const row of rows.notes!) assert.deepEqual(Object.keys(row), ["box", "hash", "note", "seq", "expires", "ready", "push"]);
  }
});

// Runs the server on this machine for the phone's tests: `node test/local.ts [port]`.
// `/everything` hands back all it ever stored, sent to Apple or logged, for the test that reads it.
// The server itself has no such call.
import { createServer } from "node:http";
import { format } from "node:util";
import { office } from "./office.ts";

const server = office(Math.floor(Date.now() / 1000));
const stored: unknown[] = [];
const logged: string[] = [];
for (const name of ["log", "info", "warn", "error", "debug", "trace"] as const) {
  console[name] = (...parts: unknown[]) => void logged.push(format(...parts));
}

createServer(async (incoming, outgoing) => {
  const parts: Buffer[] = [];
  for await (const part of incoming) parts.push(part);
  server.clock.now = Math.floor(Date.now() / 1000);
  if (incoming.url === "/everything") {
    outgoing.end(JSON.stringify({ stored, pushes: server.pushes, logged, now: server.dump() }));
    return;
  }
  const response = await server.send(
    new Request(`http://local${incoming.url}`, {
      method: incoming.method,
      headers: incoming.headers as Record<string, string>,
      body: parts.length ? Buffer.concat(parts) : undefined,
    }),
  );
  stored.push(server.dump());
  outgoing.writeHead(response.status, { "content-type": "application/json" });
  outgoing.end(Buffer.from(await response.arrayBuffer()));
}).listen(Number(process.argv[2] ?? 8787), "127.0.0.1", () => process.stdout.write("ready\n"));

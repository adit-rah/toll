// A brake on filling the database. Addresses are counted in this Worker's memory, for the hour, and
// never written down.
import { mostBoxes, newBoxesAnHour } from "./limits.ts";
import type { Env } from "./platform.ts";

let hour = 0;
const seen = new Map<string, number>();

export async function mayOpen(env: Env, request: Request, now: number): Promise<boolean> {
  if (hour !== Math.floor(now / 3600) || seen.size > 10_000) {
    hour = Math.floor(now / 3600);
    seen.clear();
  }
  // Cloudflare always says. Without it there's nothing to count by.
  const address = request.headers.get("cf-connecting-ip");
  if (address) {
    seen.set(address, (seen.get(address) ?? 0) + 1);
    if (seen.get(address)! > newBoxesAnHour) return false;
  }
  const all = await env.DB.prepare("SELECT COUNT(*) AS n FROM boxes").first<{ n: number }>();
  return all!.n < Number(env.MOST_BOXES ?? mostBoxes);
}

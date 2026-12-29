import { said } from "./call.ts";
import { wakeDue, handle, Refusal } from "./calls.ts";
import { isUp } from "./meter.ts";
import type { Context, Env, World } from "./platform.ts";
import { sweep } from "./sweep.ts";

const everyMinute = "* * * * *";

export function postOffice(world: World) {
  return {
    async fetch(request: Request, env: Env, context: Context): Promise<Response> {
      try {
        if (request.method === "GET" && new URL(request.url).pathname === "/up") {
          const up = await isUp(env, world.now());
          return new Response(up ? "up" : "down", { status: up ? 200 : 503 });
        }
        return await handle(request, env, context, world);
      } catch (error) {
        if (error instanceof Refusal) {
          return said(error.box, error.code, error.extra, error.status);
        }
        // Whatever it was stays unsaid: an error's text can hold a box number or an address.
        return new Response(null, { status: 500 });
      }
    },
    async scheduled(event: unknown, env: Env, context: Context): Promise<void> {
      context.waitUntil(wakeDue(env, context, world).catch(() => {}));
      if ((event as { cron?: string }).cron !== everyMinute) context.waitUntil(sweep(env, world.now()).catch(() => {}));
    },
  };
}

export default postOffice({
  fetch: (url, init) => fetch(url, init),
  now: () => Math.floor(Date.now() / 1000),
});

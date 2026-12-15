import { isAllowed, normalisePath, upstreamPath } from "./allowlist";
import { PRIVACY_HTML } from "./privacy";
import { Env, clearToken, getToken } from "./qf";

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type",
};

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", ...CORS },
  });
}

async function proxy(request: Request, env: Env): Promise<Response> {
  const url = new URL(request.url);
  if (!isAllowed(url.pathname)) {
    return json({ error: "path_not_allowed", path: normalisePath(url.pathname) }, 400);
  }

  const base = (env.QF_API_BASE ?? "https://apis.quran.foundation").replace(/\/+$/, "");
  const target = new URL(`${base}${upstreamPath(url.pathname)}`);
  target.search = url.search;

  const attempt = async (retry: boolean): Promise<Response> => {
    const token = await getToken(env);
    const upstream = await fetch(target.toString(), {
      headers: {
        "x-auth-token": token,
        "x-client-id": env.QF_CLIENT_ID,
        Accept: "application/json",
      },
    });

    if (upstream.status === 401 && retry) {
      await clearToken(env);
      return attempt(false);
    }

    if (!upstream.ok) {
      const text = await upstream.text();
      return new Response(text, {
        status: upstream.status,
        headers: {
          "Content-Type": upstream.headers.get("content-type") ?? "application/json",
          ...CORS,
        },
      });
    }

    const headers = new Headers(CORS);
    headers.set("Content-Type", upstream.headers.get("content-type") ?? "application/json");
    headers.set("Cache-Control", "public, max-age=120, s-maxage=600");
    return new Response(upstream.body, { status: 200, headers });
  };

  try {
    return await attempt(true);
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    return json({ error: "upstream_failure", message }, 502);
  }
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);

    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: CORS });
    }

    if (url.pathname === "/health") {
      return json({ ok: true, upstream: env.QF_API_BASE ?? "production" });
    }

    if (request.method !== "GET") {
      return json({ error: "method_not_allowed" }, 405);
    }

    if (url.pathname === "/privacy") {
      return new Response(PRIVACY_HTML, {
        headers: { "Content-Type": "text/html; charset=utf-8" },
      });
    }

    if (url.pathname.startsWith("/qf/")) {
      return proxy(request, env);
    }

    return json({ error: "not_found" }, 404);
  },
};

export { isAllowed, normalisePath, upstreamPath };

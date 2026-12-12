import { afterEach, describe, expect, it, vi } from "vitest";
import { __resetTokenMemoForTests, getToken } from "../src/qf";

const env = {
  QF_CLIENT_ID: "client-id",
  QF_CLIENT_SECRET: "client-secret",
};

function tokenResponse(token: string): Response {
  return new Response(JSON.stringify({ access_token: token, expires_in: 3600 }), {
    status: 200,
    headers: { "Content-Type": "application/json" },
  });
}

function scopeResponse(status: number): Response {
  return new Response(JSON.stringify({ error: "invalid_scope" }), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

interface CapturedCall {
  url: string;
  body: string;
  authorization: string | null;
}

function record(init: RequestInit, input: string): CapturedCall {
  const headers = (init.headers ?? {}) as Record<string, string>;
  return {
    url: String(input),
    body: String(init.body ?? ""),
    authorization: headers.Authorization ?? null,
  };
}

afterEach(() => {
  __resetTokenMemoForTests();
  vi.restoreAllMocks();
});

describe("getToken", () => {
  it("requests granular scopes and caches the result", async () => {
    const calls: CapturedCall[] = [];
    const fetcher = vi.fn(async (input: string, init: RequestInit) => {
      calls.push(record(init, input));
      return tokenResponse("token-1");
    }) as unknown as typeof fetch;

    const first = await getToken(env, fetcher);
    const second = await getToken(env, fetcher);

    expect(first).toBe("token-1");
    expect(second).toBe("token-1");
    expect(calls).toHaveLength(1);
    expect(calls[0].url).toContain("/oauth2/token");
    expect(calls[0].body).toContain("content.quran.read");
    expect(calls[0].authorization).toMatch(/^Basic /);
  });

  it("falls back to the legacy content scope on invalid_scope", async () => {
    const bodies: string[] = [];
    const fetcher = vi.fn(async (_input: string, init: RequestInit) => {
      bodies.push(String(init.body ?? ""));
      if (bodies.length === 1) return scopeResponse(400);
      return tokenResponse("legacy-token");
    }) as unknown as typeof fetch;

    const token = await getToken(env, fetcher);

    expect(token).toBe("legacy-token");
    expect(bodies).toHaveLength(2);
    expect(bodies[0]).toContain("content.quran.read");
    expect(decodeURIComponent(bodies[1])).toContain("scope=content");
  });

  it("surfaces hard failures instead of retrying", async () => {
    const fetcher = vi.fn(
      async () => new Response("nope", { status: 500 }),
    ) as unknown as typeof fetch;

    await expect(getToken(env, fetcher)).rejects.toThrow(/500/);
  });

  it("refuses to run without credentials", async () => {
    await expect(
      getToken({ QF_CLIENT_ID: "", QF_CLIENT_SECRET: "" }, fetch),
    ).rejects.toThrow(/not configured/);
  });
});

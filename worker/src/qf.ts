export interface Env {
  QF_CLIENT_ID: string;
  QF_CLIENT_SECRET: string;
  QF_TOKEN_CACHE?: KVNamespace;
  QF_API_BASE?: string;
  QF_OAUTH_BASE?: string;
}

const GRANULAR_SCOPES = [
  "content.quran.read",
  "content.translations.read",
  "content.tafsirs.read",
  "content.audio.read",
  "content.metadata.read",
  "content.sync.read",
].join(" ");

type ScopeMode = "granular" | "legacy";

interface TokenRecord {
  token: string;
  expiresAt: number;
  scopeMode: ScopeMode;
}

let memo: TokenRecord | null = null;

const cacheKey = (mode: ScopeMode) => `qf-token:${mode}`;

function oauthBase(env: Env): string {
  return (env.QF_OAUTH_BASE ?? "https://oauth2.quran.foundation").replace(/\/+$/, "");
}

async function readCache(env: Env, mode: ScopeMode): Promise<TokenRecord | null> {
  if (memo && memo.scopeMode === mode) return memo;
  if (!env.QF_TOKEN_CACHE) return null;
  const record = (await env.QF_TOKEN_CACHE.get(cacheKey(mode), "json")) as TokenRecord | null;
  if (!record) return null;
  if (record.expiresAt - 60_000 <= Date.now()) return null;
  memo = record;
  return record;
}

async function writeCache(env: Env, record: TokenRecord): Promise<void> {
  memo = record;
  if (!env.QF_TOKEN_CACHE) return;
  const ttl = Math.max(60, Math.floor((record.expiresAt - Date.now()) / 1000) - 60);
  await env.QF_TOKEN_CACHE.put(cacheKey(record.scopeMode), JSON.stringify(record), {
    expirationTtl: ttl,
  });
}

async function requestToken(
  env: Env,
  scope: string,
  scopeMode: ScopeMode,
  fetcher: typeof fetch,
): Promise<TokenRecord> {
  const basic = btoa(`${env.QF_CLIENT_ID}:${env.QF_CLIENT_SECRET}`);
  const response = await fetcher(`${oauthBase(env)}/oauth2/token`, {
    method: "POST",
    headers: {
      Authorization: `Basic ${basic}`,
      "Content-Type": "application/x-www-form-urlencoded",
    },
    body: `grant_type=client_credentials&scope=${encodeURIComponent(scope)}`,
  });

  if (!response.ok) {
    const body = await response.text();
    const error = new Error(`token request failed (${response.status}): ${body}`);
    (error as Error & { status?: number }).status = response.status;
    throw error;
  }

  const data = (await response.json()) as { access_token?: string; expires_in?: number };
  if (!data.access_token) throw new Error("token response had no access_token");

  const record: TokenRecord = {
    token: data.access_token,
    expiresAt: Date.now() + (data.expires_in ?? 3600) * 1000,
    scopeMode,
  };
  await writeCache(env, record);
  return record;
}

export async function getToken(env: Env, fetcher: typeof fetch = fetch): Promise<string> {
  if (!env.QF_CLIENT_ID || !env.QF_CLIENT_SECRET) {
    throw new Error("QF_CLIENT_ID and QF_CLIENT_SECRET are not configured");
  }

  for (const mode of ["granular", "legacy"] as ScopeMode[]) {
    const cached = await readCache(env, mode);
    if (cached) return cached.token;
  }

  try {
    const record = await requestToken(env, GRANULAR_SCOPES, "granular", fetcher);
    return record.token;
  } catch (error) {
    const status = (error as { status?: number }).status;
    if (status !== 400 && status !== 403) throw error;
    const record = await requestToken(env, "content", "legacy", fetcher);
    return record.token;
  }
}

export async function clearToken(env: Env): Promise<void> {
  memo = null;
  if (!env.QF_TOKEN_CACHE) return;
  await Promise.all([
    env.QF_TOKEN_CACHE.delete(cacheKey("granular")),
    env.QF_TOKEN_CACHE.delete(cacheKey("legacy")),
  ]);
}

export function __resetTokenMemoForTests(): void {
  memo = null;
}

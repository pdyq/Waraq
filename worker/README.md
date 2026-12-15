# Waraq content proxy

A single Cloudflare Worker that holds the Quran Foundation `client_id` / `client_secret`,
mints the OAuth2 token, and proxies an allowlist of Content API paths.

The mobile app must never hold these credentials; this Worker is the only place they exist.

## Setup

1. Create a **Backend/server app** at <https://dev-console.quran.foundation/projects> and copy
   its client id and secret.
2. Install and log in:

   ```
   cd worker
   npm install
   npx wrangler login
   ```

3. Store the credentials:

   ```
   npx wrangler secret put QF_CLIENT_ID
   npx wrangler secret put QF_CLIENT_SECRET
   ```

4. Optional but recommended: cache the token in KV.

   ```
   npx wrangler kv namespace create QF_TOKEN_CACHE
   ```

   Paste the returned id into `wrangler.toml` and uncomment the `[[kv_namespaces]]` block.

5. Deploy:

   ```
   npx wrangler deploy
   ```

## Verify

```
curl https://waraq-qf.pdyq.fyi/health
curl "https://waraq-qf.pdyq.fyi/qf/verses/by_key/2:255?translations=131&words=true&word_fields=text_uthmani"
```

The second call should return JSON. A `403` or `insufficient_scope` means the credential's
permissions are wrong or the token was minted for the wrong environment. A cached token that
expires early is cleared and retried once on a `401`.

## Endpoints the app may call

Only these paths pass the allowlist (`src/allowlist.ts`):

- `/qf/verses/by_key/{surah}:{ayah}`
- `/qf/verses/by_page/{page}`
- `/qf/chapters` and `/qf/chapters/{id}`
- `/qf/resources/sync` and `/qf/resources/snapshots/{group}/{id}`
- `/qf/resources/translations`, `/qf/resources/tafsirs`, `/qf/resources/chapter_reciters`
- `/qf/chapter_recitations/{reciter}/{chapter}`
- `/qf/recitations/{reciter}/{chapter}`

Everything else returns `400 path_not_allowed`, so the Worker cannot be used as an open QF proxy.

## Local development

```
npm run dev
npm test
npm run typecheck
```

## Responsibilities

- Attribution lives in the app (`About → Sources and credits`).
- The app, not this Worker, runs Content Sync and stores snapshots.
- Do not add a bulk export endpoint: QF terms do not allow redistributing the data as data.
- Rotate `QF_CLIENT_SECRET` in the console, then rerun `wrangler secret put`.

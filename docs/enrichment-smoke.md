# Enrichment smoke tests

Opt-in checks against real services. Not part of `test`, never run in CI; unit tests use fakes.
Keys come only from Proton Pass: copy `.env.example` to `.env` (references only).

## Classifier (Anthropic)

Checks `classifyLink` (`packages/backend/enrichment/src/classify-link.ts`) against the real API
(`claude-haiku-5-5`). Needs `ANTHROPIC_API_KEY=pass://Stash/Anthropic/api_key`.

```sh
PROTON_PASS_AGENT_REASON="stash classifier smoke test" \
  pp run --env-file .env -- pnpm --filter @stash/backend-enrichment smoke:classify
```

`packages/backend/enrichment/scripts/smoke-classify.ts` classifies 8 synthetic inputs (RU + EN;
article, video, repo, tool; one page that returned only a cookie banner) and prints a Markdown table
with type, language, tags, summary, tokens and latency. Exit 1 if a classification fails; type or
language mismatches are flagged but do not fail. It never prints the key; a failure prints only the
error's reason tag.

Expected: type and language match in all cases; summaries in the content's language; 3 to 5
lowercase English tags per link (shared vocabulary across RU and EN); the banner page falls back to
URL and title instead of inventing details; about 900 input and 100 to 160 output tokens, 1.5 to
3.5 s per call.

## Embeddings and full pipeline (Workers AI)

Checks embeddings (`@cf/baai/bge-m3`) and the real pipeline `fetchContent` → `classifyLink` →
`embeddingText` → Workers AI. Needs `ANTHROPIC_API_KEY`, `CLOUDFLARE_ACCOUNT_ID`
(`pass://Stash/Cloudflare/account_id`) and `CLOUDFLARE_API_TOKEN` (`pass://Stash/Cloudflare/api_token`,
with Workers AI access).

```sh
PROTON_PASS_AGENT_REASON="stash embeddings smoke test" \
  pp run --env-file .env -- pnpm --filter @stash/backend-enrichment smoke:embed
```

`packages/backend/enrichment/scripts/smoke-embed.ts` calls the Workers AI REST API
(`POST /accounts/{account}/ai/run/@cf/baai/bge-m3`) through the platform `HttpClient`, wrapped with
`Ai.make` so response decoding matches the Worker binding. Checks:

- **Dimension**: every vector has `Ai.embeddingDimensions` (1024) values, the Vectorize index size.
- **Cross-language similarity**: 4 synthetic topics, each in RU and EN; every same-topic RU↔EN pair
  must score a higher cosine than every different-topic pair. The same on the pipeline's vectors
  (RU and EN Wikipedia articles on one topic beat every unrelated pair).
- **Latency** per Workers AI call and per pipeline step.

Exit 1 on any failed call or check. Credentials are `Redacted` and never printed; errors print only
their tag or an HTTP status (the account id is in the request URL).

Expected: same-topic cosine 0.77 to 0.93 (synthetic) and about 0.83 (Wikipedia) against at most 0.52
and 0.60 for unrelated pairs; a Workers AI call takes 70 to 250 ms; the classifier dominates the
pipeline (1.3 to 3.5 s), fetching takes 0.3 to 1.5 s.

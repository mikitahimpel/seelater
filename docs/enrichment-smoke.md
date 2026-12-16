# Enrichment smoke tests

Opt-in checks against real services; never in `test` or CI. Keys only from Proton Pass (`.env` from
`.env.example`).

## Classifier (Anthropic)

`classifyLink` (`packages/backend/enrichment/src/classify-link.ts`) against the real API
(`claude-haiku-5-5`). Needs `ANTHROPIC_API_KEY`.

```sh
PROTON_PASS_AGENT_REASON="seelater classifier smoke test" \
  pp run --env-file .env -- pnpm --filter @seelater/backend-enrichment smoke:classify
```

`scripts/smoke-classify.ts` classifies 8 synthetic RU and EN inputs (including a cookie-banner-only
page) and prints a table. Exit 1 if a classification fails; type or language mismatches are only
flagged. Expect matching type and language, summaries in the content's language, 3 to 5 lowercase
English tags, the banner page falling back to URL and title, about 900 input and 100 to 160 output
tokens, 1.5 to 3.5 s per call.

## Embeddings and full pipeline (Workers AI)

Embeddings (`@cf/baai/bge-m3`) and the pipeline `fetchContent` → `classifyLink` → `embeddingText` →
Workers AI. Needs `ANTHROPIC_API_KEY`, `CLOUDFLARE_ACCOUNT_ID`, `CLOUDFLARE_API_TOKEN` (Workers AI
access).

```sh
PROTON_PASS_AGENT_REASON="seelater embeddings smoke test" \
  pp run --env-file .env -- pnpm --filter @seelater/backend-enrichment smoke:embed
```

`scripts/smoke-embed.ts` checks:

- Dimension: every vector has `Ai.embeddingDimensions` (1024) values.
- Cross-language similarity: 4 synthetic topics in RU and EN; every same-topic pair scores a higher
  cosine than every different-topic pair, also on the pipeline's vectors (Wikipedia articles).
- Latency per call and per pipeline step.

Exit 1 on any failure. Expect same-topic cosine 0.77 to 0.93 (Wikipedia about 0.83) against at most
0.52 and 0.60 for unrelated pairs; a Workers AI call 70 to 250 ms; classifier 1.3 to 3.5 s.

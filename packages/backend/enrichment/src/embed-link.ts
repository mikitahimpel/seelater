import * as Ai from "@seelater/backend-platform/ai";
import * as Vectors from "@seelater/backend-platform/vectors";
import * as Security from "@seelater/contracts-api/security";
import type * as Link from "@seelater/contracts-domain/link";
import * as Effect from "effect/Effect";
import * as Option from "effect/Option";
import * as ContentText from "./content-text.ts";
import * as EnrichPolicy from "./enrich-policy.ts";

export const maxEmbeddingTextLength = 4_000;

export interface EmbedInput {
  readonly title: Option.Option<string>;
  readonly summary: string;
  readonly tags: ReadonlyArray<string>;
  readonly text: string;
}

export const embeddingText = (input: EmbedInput): string =>
  ContentText.truncate(
    [Option.getOrElse(input.title, () => ""), input.summary, input.tags.join(", "), input.text]
      .map((part) => part.trim())
      .filter((part) => part !== "")
      .join("\n\n"),
    maxEmbeddingTextLength,
  );

export const embedLink = (
  id: Link.LinkId,
  input: EmbedInput,
): Effect.Effect<
  void,
  Ai.AiError | Vectors.VectorsError,
  Ai.Ai | Vectors.Vectors | Security.CurrentUser
> =>
  Effect.gen(function* () {
    const user = yield* Security.CurrentUser;
    const policy = yield* EnrichPolicy.EnrichPolicy;
    const retry = { schedule: policy.retrySchedule, times: policy.retries };
    const [values] = yield* Effect.retry(
      Ai.Ai.use((ai) => ai.embed([embeddingText(input)])),
      retry,
    );
    if (values === undefined) {
      return yield* new Ai.AiError({ model: Ai.embeddingModel, cause: "no embedding returned" });
    }
    yield* Effect.retry(
      Vectors.Vectors.use((vectors) =>
        vectors.upsert([{ id, values, metadata: { [Vectors.userIdKey]: user.id } }]),
      ),
      retry,
    );
  }).pipe(Effect.withSpan("embedLink"));

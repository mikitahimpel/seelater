import * as Context from "effect/Context";
import * as Data from "effect/Data";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Schema from "effect/Schema";

export const embeddingModel = "@cf/baai/bge-m3";

export const embeddingDimensions = 1024;

export type Embedding = ReadonlyArray<number>;

export class AiError extends Data.TaggedError("AiError")<{
  readonly model: string;
  readonly cause: unknown;
}> {}

export interface AiBinding {
  run(model: typeof embeddingModel, inputs: { text: Array<string> }): Promise<unknown>;
}

export class Ai extends Context.Service<
  Ai,
  {
    readonly embed: (
      texts: ReadonlyArray<string>,
    ) => Effect.Effect<ReadonlyArray<Embedding>, AiError>;
  }
>()("@seelater/backend-platform/Ai") {}

const EmbeddingOutput = Schema.Struct({ data: Schema.Array(Schema.Array(Schema.Number)) });

export const make = (ai: AiBinding): Ai["Service"] => ({
  embed: (texts) =>
    texts.length === 0
      ? Effect.succeed([])
      : Effect.tryPromise({
          try: () => ai.run(embeddingModel, { text: [...texts] }),
          catch: (cause) => new AiError({ model: embeddingModel, cause }),
        }).pipe(
          Effect.flatMap(Schema.decodeUnknownEffect(EmbeddingOutput)),
          Effect.mapError((cause) =>
            cause instanceof AiError ? cause : new AiError({ model: embeddingModel, cause }),
          ),
          Effect.filterOrFail(
            ({ data }) => data.length === texts.length,
            ({ data }) =>
              new AiError({
                model: embeddingModel,
                cause: `expected ${texts.length} embeddings, got ${data.length}`,
              }),
          ),
          Effect.map(({ data }) => data),
        ),
});

export const layer = (ai: AiBinding): Layer.Layer<Ai> => Layer.succeed(Ai)(make(ai));

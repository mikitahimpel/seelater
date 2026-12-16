import * as Context from "effect/Context";
import * as Data from "effect/Data";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Redacted from "effect/Redacted";
import * as Schema from "effect/Schema";

export class AnthropicConfig extends Context.Service<
  AnthropicConfig,
  { readonly apiKey: Redacted.Redacted<string> }
>()("@seelater/backend-platform/AnthropicConfig") {}

export class AnthropicConfigError extends Data.TaggedError("AnthropicConfigError")<{
  readonly cause: unknown;
}> {}

export const Env = Schema.Struct({
  ANTHROPIC_API_KEY: Schema.String.pipe(Schema.check(Schema.isNonEmpty())),
});
export type Env = typeof Env.Encoded;

export const fromEnv = (
  env: unknown,
): Effect.Effect<AnthropicConfig["Service"], AnthropicConfigError> =>
  Schema.decodeUnknownEffect(Env)(env).pipe(
    Effect.map((vars) => ({ apiKey: Redacted.make(vars.ANTHROPIC_API_KEY) })),
    Effect.mapError(
      () => new AnthropicConfigError({ cause: "ANTHROPIC_API_KEY must be a non-empty string" }),
    ),
  );

export const layerFromEnv = (env: unknown): Layer.Layer<AnthropicConfig, AnthropicConfigError> =>
  Layer.effect(AnthropicConfig)(fromEnv(env));

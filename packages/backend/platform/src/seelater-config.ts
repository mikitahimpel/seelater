import * as Context from "effect/Context";
import * as Data from "effect/Data";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Schema from "effect/Schema";

export class SeeLaterConfig extends Context.Service<
  SeeLaterConfig,
  {
    readonly ownerEmail?: string;
    readonly webOrigin: string;
    readonly mcpOrigin?: string;
    readonly archiveAfterDays: number;
  }
>()("@seelater/backend-platform/SeeLaterConfig") {}

export const defaultArchiveAfterDays = 30;

export class SeeLaterConfigError extends Data.TaggedError("SeeLaterConfigError")<{
  readonly cause: unknown;
}> {}

const NonEmpty = Schema.String.pipe(Schema.check(Schema.isNonEmpty()));

const Origin = NonEmpty.pipe(
  Schema.check(
    Schema.makeFilter((value: string) => URL.canParse(value) && new URL(value).origin === value, {
      expected: "an origin such as https://example.com (scheme and host, no path)",
    }),
  ),
);

const PositiveIntFromString = Schema.NumberFromString.pipe(
  Schema.check(Schema.isInt(), Schema.isGreaterThanOrEqualTo(1)),
);

export const Env = Schema.Struct({
  OWNER_EMAIL: Schema.optional(Schema.String),
  WEB_ORIGIN: Origin,
  MCP_ORIGIN: Schema.optional(Origin),
  ARCHIVE_AFTER_DAYS: Schema.optional(PositiveIntFromString),
});
export type Env = typeof Env.Encoded;

export const fromEnv = (
  env: unknown,
): Effect.Effect<SeeLaterConfig["Service"], SeeLaterConfigError> =>
  Schema.decodeUnknownEffect(Env)(env).pipe(
    Effect.map((vars) => ({
      ...(vars.OWNER_EMAIL === undefined || vars.OWNER_EMAIL.trim() === ""
        ? {}
        : { ownerEmail: vars.OWNER_EMAIL.trim() }),
      webOrigin: vars.WEB_ORIGIN,
      ...(vars.MCP_ORIGIN === undefined ? {} : { mcpOrigin: vars.MCP_ORIGIN }),
      archiveAfterDays: vars.ARCHIVE_AFTER_DAYS ?? defaultArchiveAfterDays,
    })),
    Effect.mapError((cause) => new SeeLaterConfigError({ cause })),
  );

export const layerFromEnv = (env: unknown): Layer.Layer<SeeLaterConfig, SeeLaterConfigError> =>
  Layer.effect(SeeLaterConfig)(fromEnv(env));

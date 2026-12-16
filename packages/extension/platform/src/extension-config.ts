import * as Context from "effect/Context";
import * as Data from "effect/Data";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Redacted from "effect/Redacted";
import * as Schema from "effect/Schema";
import type { BrowserError } from "./browser-error.ts";
import * as Storage from "./browser-storage.ts";
import * as HostApp from "./host-app.ts";

export interface Config {
  readonly apiBaseUrl: URL;
  readonly deviceToken: Redacted.Redacted<string>;
}

const Stored = Schema.Struct({
  apiBaseUrl: Schema.String.pipe(
    Schema.check(Schema.isPattern(/^https?:\/\//)),
    Schema.decodeTo(Schema.URLFromString),
  ),
  deviceToken: Schema.RedactedFromValue(
    Schema.String.pipe(Schema.check(Schema.isNonEmpty(), Schema.isTrimmed())),
  ),
});

export const storageKey = "stash/config";

export class ConfigError extends Data.TaggedError("ConfigError")<{
  readonly reason: "Missing" | "Invalid" | "Managed";
  readonly cause?: unknown;
}> {}

export class ExtensionConfig extends Context.Service<
  ExtensionConfig,
  {
    readonly get: Effect.Effect<Config, ConfigError | BrowserError>;
    readonly set: (config: {
      readonly apiBaseUrl: string;
      readonly deviceToken: Redacted.Redacted<string>;
    }) => Effect.Effect<void, ConfigError | BrowserError>;
    readonly clear: Effect.Effect<void, BrowserError>;
  }
>()("@seelater/ext-platform/ExtensionConfig") {}

const decode = Schema.decodeUnknownEffect(Stored);

export const layer: Layer.Layer<ExtensionConfig, never, Storage.Storage> = Layer.effect(
  ExtensionConfig,
)(
  Effect.gen(function* () {
    const storage = yield* Storage.Storage;
    return {
      get: Effect.flatMap(storage.get(storageKey), (stored) =>
        Option.match(stored, {
          onNone: () => Effect.fail(new ConfigError({ reason: "Missing" })),
          onSome: (value) =>
            decode(value).pipe(
              Effect.mapError((cause) => new ConfigError({ reason: "Invalid", cause })),
            ),
        }),
      ),
      set: (config) => {
        const stored = {
          apiBaseUrl: config.apiBaseUrl.trim(),
          deviceToken: Redacted.value(config.deviceToken).trim(),
        };
        return decode(stored).pipe(
          Effect.mapError((cause) => new ConfigError({ reason: "Invalid", cause })),
          Effect.andThen(storage.set(storageKey, stored)),
        );
      },
      clear: storage.remove(storageKey),
    };
  }),
);

export const hostAppRequest = { type: "stash/config" } as const;

const HostAppAnswer = Schema.Union([
  Schema.Struct({
    state: Schema.Literal("signed-in"),
    apiBaseUrl: Stored.fields.apiBaseUrl,
    deviceToken: Stored.fields.deviceToken,
  }),
  Schema.Struct({ state: Schema.Literal("signed-out") }),
]);

const decodeHostAppAnswer = Schema.decodeUnknownEffect(HostAppAnswer);

export const layerHostApp: Layer.Layer<ExtensionConfig, never, HostApp.HostApp> = Layer.effect(
  ExtensionConfig,
)(
  Effect.gen(function* () {
    const hostApp = yield* HostApp.HostApp;
    return {
      get: hostApp.request(hostAppRequest).pipe(
        Effect.flatMap((answer) =>
          decodeHostAppAnswer(answer).pipe(
            Effect.mapError((cause) => new ConfigError({ reason: "Invalid", cause })),
          ),
        ),
        Effect.flatMap((answer) =>
          answer.state === "signed-in"
            ? Effect.succeed({ apiBaseUrl: answer.apiBaseUrl, deviceToken: answer.deviceToken })
            : Effect.fail(new ConfigError({ reason: "Missing" })),
        ),
      ),
      set: () => Effect.fail(new ConfigError({ reason: "Managed" })),
      clear: Effect.void,
    };
  }),
);

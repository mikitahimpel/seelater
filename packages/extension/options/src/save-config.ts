import type * as Security from "@seelater/contracts-api/security";
import * as ExtensionConfig from "@seelater/ext-platform/extension-config";
import * as SeeLaterApiClient from "@seelater/ext-platform/seelater-api-client";
import * as Effect from "effect/Effect";
import * as Option from "effect/Option";
import * as Redacted from "effect/Redacted";

export interface Input {
  readonly apiBaseUrl: string;
  readonly deviceToken: string;
}

export type Result =
  | { readonly _tag: "Saved"; readonly principal: Security.Principal }
  | { readonly _tag: "Failed"; readonly message: string };

export const load: Effect.Effect<string, never, ExtensionConfig.ExtensionConfig> = Effect.flatMap(
  ExtensionConfig.ExtensionConfig,
  (config) => config.get,
).pipe(
  Effect.map((config) => config.apiBaseUrl.toString()),
  Effect.orElseSucceed(() => ""),
);

export const save = Effect.fnUntraced(function* (input: Input) {
  const config = yield* ExtensionConfig.ExtensionConfig;
  const client = yield* SeeLaterApiClient.SeeLaterApiClient;
  const previous = yield* config.get.pipe(
    Effect.map(Option.some),
    Effect.catchTag("ConfigError", () => Effect.succeed(Option.none())),
  );
  yield* config.set({
    apiBaseUrl: input.apiBaseUrl,
    deviceToken: Redacted.make(input.deviceToken),
  });
  return yield* client.auth.me().pipe(
    Effect.tapError(() =>
      Option.match(previous, {
        onNone: () => config.clear,
        onSome: (it) =>
          config.set({ apiBaseUrl: it.apiBaseUrl.toString(), deviceToken: it.deviceToken }),
      }).pipe(Effect.ignore),
    ),
  );
});

const message = (error: Effect.Error<ReturnType<typeof save>>): string => {
  switch (error._tag) {
    case "ConfigError":
      return "Enter an http(s) API URL and a device token.";
    case "Unauthorized":
      return "The API rejected this device token.";
    case "BrowserError":
      return "Could not access extension storage.";
    default:
      return "Could not reach the API at this URL.";
  }
};

export const submit = (input: Input) =>
  save(input).pipe(
    Effect.match({
      onFailure: (error): Result => ({ _tag: "Failed", message: message(error) }),
      onSuccess: (principal): Result => ({ _tag: "Saved", principal }),
    }),
  );

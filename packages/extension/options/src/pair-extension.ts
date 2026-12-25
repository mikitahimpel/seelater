import * as Pairing from "@seelater/contracts-domain/pairing";
import type * as Device from "@seelater/contracts-domain/device";
import * as BrowserIdentity from "@seelater/ext-platform/browser-identity";
import * as Tabs from "@seelater/ext-platform/browser-tabs";
import * as ExtensionConfig from "@seelater/ext-platform/extension-config";
import * as SeeLaterApiClient from "@seelater/ext-platform/seelater-api-client";
import * as Duration from "effect/Duration";
import * as Effect from "effect/Effect";
import * as Option from "effect/Option";
import * as Base64Url from "effect/encoding/Base64Url";
import * as Schedule from "effect/Schedule";

export const pollInterval = Duration.seconds(2);

export const waitAtMost = Duration.minutes(Pairing.pairingTtlMinutes + 5);

export type Result =
  | { readonly _tag: "Connected"; readonly webOrigin: string }
  | { readonly _tag: "Failed"; readonly message: string };

export const webOrigin = (input: string): string | undefined => {
  const trimmed = input.trim();
  if (trimmed === "") return undefined;
  try {
    const url = new URL(/^[a-z][a-z0-9+.-]*:\/\//i.test(trimmed) ? trimmed : `https://${trimmed}`);
    return url.protocol === "https:" || url.protocol === "http:" ? url.origin : undefined;
  } catch {
    return undefined;
  }
};

export const webOriginOfApi = (apiBaseUrl: string): string =>
  apiBaseUrl === "" ? "" : (webOrigin(apiBaseUrl.replace(/\/api\/?$/, "")) ?? "");

export const generateCode: Effect.Effect<Pairing.PairingCode> = Effect.sync(() =>
  Pairing.PairingCode.make(Base64Url.encode(crypto.getRandomValues(new Uint8Array(32)))),
);

export const checkValue = (code: Pairing.PairingCode): string => code.slice(0, 4);

export const approveUrl = (
  origin: string,
  code: Pairing.PairingCode,
  browser: Device.ExtensionBrowser,
): string => `${origin}/connect/extension?code=${encodeURIComponent(code)}&browser=${browser}`;

class InvalidOrigin {
  readonly _tag = "InvalidOrigin";
}

export const pair = Effect.fnUntraced(function* (
  input: string,
  onCheck: (check: string) => void = () => {},
) {
  const origin = webOrigin(input);
  if (origin === undefined) return yield* Effect.fail(new InvalidOrigin());
  const code = yield* generateCode;
  onCheck(checkValue(code));
  const tabs = yield* Tabs.Tabs;
  const browser = yield* (yield* BrowserIdentity.BrowserIdentity).current;
  const here = yield* tabs.current;
  yield* tabs.open(approveUrl(origin, code, browser));
  const apiBaseUrl = `${origin}/api`;
  const client = yield* SeeLaterApiClient.anonymous(apiBaseUrl);
  const created = yield* client.pairings.claim({ payload: { code } }).pipe(
    Effect.retry({
      while: (error) => error._tag === "NotFound",
      schedule: Schedule.spaced(pollInterval),
    }),
    Effect.timeout(waitAtMost),
  );
  const config = yield* ExtensionConfig.ExtensionConfig;
  yield* config.set({ apiBaseUrl, deviceToken: created.token });
  yield* Option.match(here, {
    onNone: () => Effect.void,
    onSome: (tab) => Effect.ignore(tabs.focus(tab.id)),
  });
  return origin;
});

const message = (error: Effect.Error<ReturnType<typeof pair>>): string => {
  switch (error._tag) {
    case "InvalidOrigin":
      return "Enter the address of your SeeLater, for example https://seelater.example.com.";
    case "TimeoutError":
    case "NotFound":
      return "Not approved in time. Connect again to retry.";
    case "ConfigError":
    case "BrowserError":
      return "Could not save the connection in the extension's storage.";
    default:
      return "Could not reach SeeLater at this address. Check your connection and try again.";
  }
};

export const connect = (input: string, onCheck?: (check: string) => void) =>
  pair(input, onCheck).pipe(
    Effect.match({
      onFailure: (error): Result => ({ _tag: "Failed", message: message(error) }),
      onSuccess: (origin): Result => ({ _tag: "Connected", webOrigin: origin }),
    }),
  );

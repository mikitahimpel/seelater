import * as Clipboard from "@seelater/ext-platform/browser-clipboard";
import * as Storage from "@seelater/ext-platform/browser-storage";
import * as SeeLaterApiClient from "@seelater/ext-platform/seelater-api-client";
import * as Effect from "effect/Effect";
import * as Option from "effect/Option";

export const copiedKey = "seelater/popup/claude-address-copied";

export const guidePath = "/settings/devices";

export const address: Effect.Effect<
  string | null,
  never,
  Storage.Storage | SeeLaterApiClient.SeeLaterApiClient
> = Effect.gen(function* () {
  const copied = yield* (yield* Storage.Storage).get(copiedKey);
  if (Option.isSome(copied) && copied.value === true) return null;
  const client = yield* SeeLaterApiClient.SeeLaterApiClient;
  const info = yield* client.connect.info();
  return info.mcpUrl;
}).pipe(Effect.orElseSucceed(() => null));

export const copy = (
  connector: string,
): Effect.Effect<boolean, never, Clipboard.Clipboard | Storage.Storage> =>
  Effect.gen(function* () {
    yield* (yield* Clipboard.Clipboard).write(connector);
    yield* (yield* Storage.Storage).set(copiedKey, true);
    return true;
  }).pipe(Effect.orElseSucceed(() => false));

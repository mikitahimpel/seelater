import type * as Device from "@stash/contracts-domain/device";
import * as ExtensionConfig from "@stash/ext-platform/extension-config";
import * as Storage from "@stash/ext-platform/browser-storage";
import * as StashApiClient from "@stash/ext-platform/stash-api-client";
import * as TabSync from "@stash/ext-tab-sync/tab-sync";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as Option from "effect/Option";

export interface LastSave {
  readonly title: string;
  readonly at: number;
}

export type View =
  | { readonly _tag: "NotPaired"; readonly webOrigin: string }
  | {
      readonly _tag: "Paired";
      readonly webOrigin: string;
      readonly deviceName: string | null;
      readonly mode: Device.DeviceMode | null;
      readonly lastSave: LastSave | null;
      readonly tabSync: TabSync.LastSync | null;
    }
  | { readonly _tag: "Unreachable"; readonly webOrigin: string };

const device = Effect.fnUntraced(function* (deviceId: string) {
  const client = yield* StashApiClient.StashApiClient;
  const [devices, activity] = yield* Effect.all(
    [
      client.devices.list().pipe(Effect.orElseSucceed(() => [])),
      client.devices.activity().pipe(Effect.orElseSucceed(() => [])),
    ],
    { concurrency: "unbounded" },
  );
  const lastSave = activity.find((it) => it.deviceId === deviceId)?.lastSave ?? null;
  const own = devices.find((it) => it.id === deviceId);
  return {
    deviceName: own?.name ?? null,
    mode: own?.mode ?? null,
    lastSave:
      lastSave === null
        ? null
        : { title: lastSave.title ?? lastSave.url, at: DateTime.toEpochMillis(lastSave.at) },
  };
});

export const load = (
  builtInOrigin: string,
): Effect.Effect<
  View,
  never,
  ExtensionConfig.ExtensionConfig | StashApiClient.StashApiClient | Storage.Storage
> =>
  Effect.gen(function* () {
    const config = yield* (yield* ExtensionConfig.ExtensionConfig).get;
    const webOrigin = config.apiBaseUrl.origin;
    const client = yield* StashApiClient.StashApiClient;
    return yield* Effect.gen(function* () {
      const principal = yield* client.auth.me();
      const details =
        principal.kind === "device"
          ? yield* device(principal.deviceId)
          : { deviceName: null, mode: null, lastSave: null };
      const tabSync = Option.getOrNull(yield* TabSync.lastSync);
      return { _tag: "Paired", webOrigin, ...details, tabSync } satisfies View;
    }).pipe(
      Effect.catch((error) =>
        Effect.succeed<View>(
          error._tag === "Unauthorized" || error._tag === "ConfigError"
            ? { _tag: "NotPaired", webOrigin }
            : { _tag: "Unreachable", webOrigin },
        ),
      ),
    );
  }).pipe(Effect.orElseSucceed((): View => ({ _tag: "NotPaired", webOrigin: builtInOrigin })));

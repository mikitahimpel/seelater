import * as Alarms from "@seelater/ext-platform/browser-alarms";
import * as Storage from "@seelater/ext-platform/browser-storage";
import * as Spaces from "@seelater/ext-platform/browser-spaces";
import * as Tabs from "@seelater/ext-platform/browser-tabs";
import * as ExtensionConfig from "@seelater/ext-platform/extension-config";
import * as SeeLaterApiClient from "@seelater/ext-platform/seelater-api-client";
import * as Cause from "effect/Cause";
import * as DateTime from "effect/DateTime";
import * as Duration from "effect/Duration";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";
import * as Stream from "effect/Stream";
import * as TabsSnapshot from "./tabs-snapshot.ts";

export const alarmName = "stash/tab-sync";

export const lastHashKey = "stash/tab-sync/last-hash";

export const retryAlarmName = "stash/tab-sync/retry";

export const retryDelayInMinutes = 0.5;

export const openedAtKey = "stash/tab-sync/opened-at";

const OpenedAtEntries = Schema.Array(
  Schema.Tuple([Schema.Number, Schema.NullOr(Schema.String), Schema.Number]),
);
const decodeOpenedAt = Schema.decodeUnknownOption(OpenedAtEntries);

export const lastSyncKey = "stash/tab-sync/last-sync";

export const LastSync = Schema.Struct({ at: Schema.Number, tabs: Schema.Number });
export type LastSync = typeof LastSync.Type;

const decodeLastSync = Schema.decodeUnknownOption(LastSync);

export const lastSync: Effect.Effect<
  Option.Option<LastSync>,
  never,
  Storage.Storage
> = Effect.flatMap(Storage.Storage, (storage) => storage.get(lastSyncKey)).pipe(
  Effect.map(Option.flatMap(decodeLastSync)),
  Effect.orElseSucceed(() => Option.none()),
);

export interface Options {
  readonly periodInMinutes?: number;
  readonly debounce?: Duration.Input;
}

export type Outcome = "posted" | "skipped";

export const sync = Effect.gen(function* () {
  const tabs = yield* Tabs.Tabs;
  const storage = yield* Storage.Storage;
  const client = yield* SeeLaterApiClient.SeeLaterApiClient;

  const now = yield* DateTime.now;
  const open = yield* tabs.query();
  const known: TabsSnapshot.OpenedAt = new Map(
    Option.getOrElse(
      Option.flatMap(
        yield* storage.get(openedAtKey).pipe(Effect.orElseSucceed(Option.none)),
        decodeOpenedAt,
      ),
      () => [],
    ).map(([id, url, at]) => [id, { url, at }] as const),
  );
  const openedAt = TabsSnapshot.trackOpened(known, open, DateTime.toEpochMillis(now));
  if (openedAt.size !== known.size || [...openedAt].some(([id, seen]) => known.get(id) !== seen)) {
    yield* storage.set(
      openedAtKey,
      [...openedAt].map(([id, seen]) => [id, seen.url, seen.at]),
    );
  }
  const spaces = yield* (yield* Spaces.SpaceOf).spaces(open);
  const openTabs = TabsSnapshot.fromTabs(open, now, openedAt, spaces);
  const hash = TabsSnapshot.hash(openTabs);
  const inStep = storage.set(lastSyncKey, {
    at: DateTime.toEpochMillis(now),
    tabs: openTabs.length,
  } satisfies LastSync);
  if (Option.getOrUndefined(yield* storage.get(lastHashKey)) === hash) {
    yield* inStep;
    return "skipped" as Outcome;
  }

  const principal = yield* client.auth.me();
  if (principal.kind !== "device") {
    return yield* Effect.die(new Error("The API token does not belong to a device"));
  }
  yield* client.tabs.report({
    params: { id: principal.deviceId },
    payload: { takenAt: now, tabs: openTabs },
  });
  yield* storage.set(lastHashKey, hash);
  yield* inStep;
  return "posted" as Outcome;
});

export const syncNow = Effect.flatMap(Storage.Storage, (storage) =>
  storage.remove(lastHashKey),
).pipe(Effect.andThen(sync));

const logFailure = (cause: Cause.Cause<unknown>) => {
  const error = Cause.squash(cause);
  if (error instanceof ExtensionConfig.ConfigError) {
    return Effect.logDebug("Tab sync skipped: no usable config").pipe(
      Effect.annotateLogs({ reason: error.reason }),
    );
  }
  const tag =
    typeof error === "object" && error !== null && "_tag" in error ? String(error._tag) : "Defect";
  return Effect.logWarning("Tab sync failed").pipe(Effect.annotateLogs({ error: tag }));
};

const run = (options: Options) =>
  Effect.gen(function* () {
    const alarms = yield* Alarms.Alarms;
    const tabs = yield* Tabs.Tabs;
    const storage = yield* Storage.Storage;

    yield* alarms.list.pipe(
      Effect.flatMap((existing) =>
        existing.some((alarm) => alarm.name === alarmName)
          ? Effect.void
          : alarms.create(alarmName, { periodInMinutes: options.periodInMinutes ?? 5 }),
      ),
      Effect.catchCause(logFailure),
    );

    const triggers = Stream.mergeAll(
      [
        Stream.make("start" as const),
        alarms.fired.pipe(
          Stream.filter((alarm) => alarm.name === alarmName || alarm.name === retryAlarmName),
          Stream.as("alarm" as const),
        ),
        tabs.changed.pipe(
          Stream.debounce(options.debounce ?? "1500 millis"),
          Stream.as("tabs" as const),
        ),
        storage.changes.pipe(
          Stream.filter((change) => change.key === ExtensionConfig.storageKey),
          Stream.as("config" as const),
        ),
      ],
      { concurrency: "unbounded" },
    );

    const retryLater = (cause: Cause.Cause<unknown>) =>
      Cause.squash(cause) instanceof ExtensionConfig.ConfigError
        ? Effect.void
        : alarms
            .create(retryAlarmName, { delayInMinutes: retryDelayInMinutes })
            .pipe(Effect.ignore);

    yield* Stream.runForEach(triggers, (trigger) =>
      (trigger === "config" ? storage.remove(lastHashKey) : Effect.void).pipe(
        Effect.andThen(sync),
        Effect.catchCause((cause) => Effect.andThen(logFailure(cause), retryLater(cause))),
      ),
    );
  });

export const layer = (
  options: Options = {},
): Layer.Layer<
  never,
  never,
  Alarms.Alarms | Tabs.Tabs | Spaces.SpaceOf | Storage.Storage | SeeLaterApiClient.SeeLaterApiClient
> => Layer.effectDiscard(Effect.forkScoped(run(options)));

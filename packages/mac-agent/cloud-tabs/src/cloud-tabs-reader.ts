import * as Link from "@seelater/contracts-domain/link";
import * as Tab from "@seelater/contracts-domain/tab";
import { Config, Context, DateTime, Effect, Layer, Schema } from "effect";
import { homedir } from "node:os";
import { join } from "node:path";
import { DatabaseSync } from "node:sqlite";

export const defaultPath = (home: string): string =>
  join(home, "Library/Containers/com.apple.Safari/Data/Library/Safari/CloudTabs.db");

export const pathEnvVar = "STASH_CLOUD_TABS_DB";

export class CloudTabsReadError extends Schema.TaggedError<CloudTabsReadError>()(
  "CloudTabsReadError",
  {
    path: Schema.String,
    message: Schema.String,
  },
) {}

export interface CloudDevice {
  readonly name: string | null;
  readonly snapshot: Tab.TabsSnapshot;
}

export class CloudTabsReader extends Context.Service<
  CloudTabsReader,
  {
    readonly read: Effect.Effect<ReadonlyArray<CloudDevice>, CloudTabsReadError>;
  }
>()("@seelater/mac-agent/CloudTabsReader") {}

const DeviceRow = Schema.Struct({
  device_uuid: Schema.String,
  device_name: Schema.NullOr(Schema.String),
});

const TabRow = Schema.Struct({
  device_uuid: Schema.String,
  title: Schema.NullOr(Schema.String),
  url: Schema.NullOr(Schema.String),
});

const Rows = Schema.Struct({
  devices: Schema.Array(DeviceRow),
  tabs: Schema.Array(TabRow),
});

const decodeRows = Schema.decodeUnknownEffect(Rows);
const decodeSnapshot = Schema.decodeUnknownEffect(Tab.TabsSnapshot);
const isUrl = Schema.is(Link.Url);

const query = (path: string) =>
  Effect.acquireUseRelease(
    Effect.try({
      try: () => new DatabaseSync(path, { readOnly: true }),
      catch: (error) => new CloudTabsReadError({ path, message: String(error) }),
    }),
    (db) =>
      Effect.try({
        try: () => ({
          devices: db.prepare("SELECT device_uuid, device_name FROM cloud_tab_devices").all(),
          tabs: db.prepare("SELECT device_uuid, title, url FROM cloud_tabs").all(),
        }),
        catch: (error) => new CloudTabsReadError({ path, message: String(error) }),
      }),
    (db) => Effect.sync(() => db.close()),
  );

export const make = (path: string): CloudTabsReader["Service"] => ({
  read: Effect.gen(function* () {
    const rows = yield* query(path).pipe(
      Effect.flatMap(decodeRows),
      Effect.mapError((error) =>
        error instanceof CloudTabsReadError
          ? error
          : new CloudTabsReadError({ path, message: `Unexpected CloudTabs.db rows: ${error}` }),
      ),
    );
    const takenAt = DateTime.formatIso(yield* DateTime.now);

    const names = new Map<string, string | null>();
    for (const device of rows.devices) names.set(device.device_uuid, device.device_name || null);
    for (const tab of rows.tabs) if (!names.has(tab.device_uuid)) names.set(tab.device_uuid, null);

    return yield* Effect.forEach(names, ([uuid, name]) =>
      decodeSnapshot({
        deviceId: uuid,
        takenAt,
        tabs: rows.tabs
          .filter((tab) => tab.device_uuid === uuid && isUrl(tab.url))
          .map((tab) => ({
            url: tab.url,
            title: tab.title || null,
            openedAt: null,
            lastSeenAt: takenAt,
          })),
      }).pipe(
        Effect.map((snapshot): CloudDevice => ({ name, snapshot })),
        Effect.mapError(
          (error) => new CloudTabsReadError({ path, message: `Invalid tabs of ${uuid}: ${error}` }),
        ),
      ),
    );
  }),
});

export const layer = (path: string): Layer.Layer<CloudTabsReader> =>
  Layer.succeed(CloudTabsReader, make(path));

export const layerConfig: Layer.Layer<CloudTabsReader, Config.ConfigError> = Layer.effect(
  CloudTabsReader,
  Effect.gen(function* () {
    const path = yield* Config.String(pathEnvVar).pipe(Config.withDefault(defaultPath(homedir())));
    return make(path);
  }),
);

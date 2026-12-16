import * as D1Database from "@seelater/backend-platform/d1-database";
import * as Security from "@seelater/contracts-api/security";
import * as Device from "@seelater/contracts-domain/device";
import * as Link from "@seelater/contracts-domain/link";
import * as Space from "@seelater/contracts-domain/space";
import * as Tab from "@seelater/contracts-domain/tab";
import * as Context from "effect/Context";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";
import * as SpaceColumns from "@seelater/backend-links/space-columns";

export interface DeviceSnapshot {
  readonly device: Device.Device;
  readonly snapshot: Tab.TabsSnapshot | null;
}

export class OpenTabsRepo extends Context.Service<
  OpenTabsRepo,
  {
    readonly replace: (
      deviceId: Device.DeviceId,
      takenAt: DateTime.Utc,
      tabs: ReadonlyArray<Tab.OpenTab>,
    ) => Effect.Effect<Tab.TabsSnapshot, D1Database.DatabaseError, Security.CurrentUser>;
    readonly listAll: Effect.Effect<
      ReadonlyArray<DeviceSnapshot>,
      D1Database.DatabaseError,
      Security.CurrentUser
    >;
    readonly countReport: (
      deviceId: Device.DeviceId,
      nowMillis: number,
      windowMillis: number,
    ) => Effect.Effect<
      { readonly count: number; readonly endsAt: number },
      D1Database.DatabaseError,
      Security.CurrentUser
    >;
  }
>()("@seelater/backend-tabs/OpenTabsRepo") {}

const DeviceRow = Schema.Struct({
  ...Device.Device.fields,
  tabsTakenAt: Schema.NullOr(Schema.DateTimeUtcFromString),
});

const TabRow = Schema.Struct({
  deviceId: Device.DeviceId,
  url: Link.Url,
  title: Schema.NullOr(Schema.String),
  openedAt: Schema.NullOr(Schema.DateTimeUtcFromString),
  lastSeenAt: Schema.DateTimeUtcFromString,
  lastActiveAt: Schema.NullOr(Schema.DateTimeUtcFromString),
  windowId: Schema.NullOr(Schema.String),
  windowName: Schema.NullOr(Schema.String),
  faviconUrl: Schema.NullOr(Link.Url),
  spaceName: Schema.NullOr(Schema.String),
  spaceColor: Schema.NullOr(Schema.String),
});

const toOpenTab = (row: typeof TabRow.Type): Tab.OpenTab => ({
  url: row.url,
  title: row.title,
  openedAt: row.openedAt,
  lastSeenAt: row.lastSeenAt,
  ...(row.lastActiveAt === null ? {} : { lastActiveAt: row.lastActiveAt }),
  ...(row.windowId === null
    ? {}
    : {
        window: {
          id: row.windowId,
          ...(row.windowName === null ? {} : { name: row.windowName }),
        },
      }),
  ...(row.faviconUrl === null ? {} : { faviconUrl: row.faviconUrl }),
  ...spaceField(SpaceColumns.fromColumns(row.spaceName, row.spaceColor)),
});

const spaceField = (space: Space.Space | null) => (space === null ? {} : { space });

const InsertedTabRow = Schema.Struct({ ...TabRow.fields, id: Schema.Number });

const CountRow = Schema.Struct({ count: Schema.Number, start: Schema.Number });

const deviceColumns = `id, name, kind, mode, created_at AS createdAt,
  tabs_taken_at AS tabsTakenAt`;
const tabColumns = `device_id AS deviceId, url, title, opened_at AS openedAt,
  last_seen_at AS lastSeenAt, last_active_at AS lastActiveAt, window_id AS windowId,
  window_name AS windowName, favicon_url AS faviconUrl, space_name AS spaceName,
  space_color AS spaceColor`;

const withTabs = (
  devices: ReadonlyArray<typeof DeviceRow.Type>,
  tabs: ReadonlyArray<typeof TabRow.Type>,
): ReadonlyArray<DeviceSnapshot> => {
  const byDevice = Map.groupBy(tabs, (tab) => tab.deviceId);
  return devices.map(({ tabsTakenAt, ...device }) => ({
    device,
    snapshot:
      tabsTakenAt === null
        ? null
        : {
            deviceId: device.id,
            takenAt: tabsTakenAt,
            tabs: (byDevice.get(device.id) ?? []).map(toOpenTab),
          },
  }));
};

const iso = (value: DateTime.Utc | undefined | null) =>
  value === undefined || value === null ? null : DateTime.formatIso(value);

export const make = Effect.gen(function* () {
  const db = yield* D1Database.Database;
  const provide = Effect.provideService(D1Database.Database, db);

  return OpenTabsRepo.of({
    replace: Effect.fnUntraced(function* (deviceId, takenAt, tabs) {
      const user = yield* Security.CurrentUser;
      const taken = DateTime.formatIso(takenAt);
      const rows = JSON.stringify(
        tabs.map((tab) => ({
          url: tab.url,
          title: tab.title,
          openedAt: iso(tab.openedAt),
          lastActiveAt: iso(tab.lastActiveAt),
          windowId: tab.window?.id ?? null,
          windowName: tab.window?.name ?? null,
          faviconUrl: tab.faviconUrl ?? null,
          spaceName: tab.space?.name ?? null,
          spaceColor: tab.space?.color ?? null,
        })),
      );
      const insert = D1Database.statement(
        `INSERT INTO open_tabs (device_id, user_id, url, title, opened_at, last_seen_at,
              last_active_at, window_id, window_name, favicon_url, space_name, space_color)
            SELECT ?1, ?4, json_extract(t.value, '$.url'), json_extract(t.value, '$.title'),
              COALESCE(
                (SELECT MIN(o.opened_at) FROM open_tabs o
                  WHERE o.device_id = ?1 AND o.user_id = ?4
                    AND o.url = json_extract(t.value, '$.url')),
                json_extract(t.value, '$.openedAt'),
                ?2
              ),
              ?2,
              json_extract(t.value, '$.lastActiveAt'),
              json_extract(t.value, '$.windowId'),
              json_extract(t.value, '$.windowName'),
              json_extract(t.value, '$.faviconUrl'),
              json_extract(t.value, '$.spaceName'),
              json_extract(t.value, '$.spaceColor')
            FROM json_each(?3) AS t
            WHERE EXISTS (SELECT 1 FROM devices d WHERE d.id = ?1 AND d.user_id = ?4)
            ORDER BY t.key
            RETURNING id, ${tabColumns}`,
        deviceId,
        taken,
        rows,
        user.id,
      );
      const [inserted] = yield* db.batch([
        insert,
        D1Database.statement(
          `DELETE FROM open_tabs WHERE device_id = ?1 AND user_id = ?3 AND id NOT IN (
            SELECT id FROM open_tabs WHERE device_id = ?1 AND user_id = ?3
              ORDER BY id DESC LIMIT ?2)`,
          deviceId,
          tabs.length,
          user.id,
        ),
        D1Database.sql`UPDATE devices SET tabs_taken_at = ${taken}
          WHERE id = ${deviceId} AND user_id = ${user.id}`,
      ]);
      const written = yield* D1Database.decodeReturned(
        InsertedTabRow,
        insert,
      )(inserted!).pipe(provide);
      return {
        deviceId,
        takenAt,
        tabs: [...written].sort((a, b) => a.id - b.id).map(toOpenTab),
      };
    }),
    listAll: Effect.gen(function* () {
      const user = yield* Security.CurrentUser;
      const devices = yield* D1Database.query(DeviceRow)(
        D1Database.statement(
          `SELECT ${deviceColumns} FROM devices WHERE user_id = ? ORDER BY created_at, rowid`,
          user.id,
        ),
      );
      const tabs = yield* D1Database.query(TabRow)(
        D1Database.statement(
          `SELECT ${tabColumns} FROM open_tabs WHERE user_id = ? ORDER BY id`,
          user.id,
        ),
      );
      return withTabs(devices, tabs);
    }).pipe(provide),
    countReport: Effect.fnUntraced(function* (deviceId, nowMillis, windowMillis) {
      const user = yield* Security.CurrentUser;
      return yield* D1Database.queryFirst(CountRow)(
        D1Database.statement(
          `UPDATE devices SET
              tabs_window_count = CASE
                WHEN tabs_window_start IS NULL OR tabs_window_start + ?2 <= ?1 THEN 1
                ELSE tabs_window_count + 1 END,
              tabs_window_start = CASE
                WHEN tabs_window_start IS NULL OR tabs_window_start + ?2 <= ?1 THEN ?1
                ELSE tabs_window_start END
            WHERE id = ?3 AND user_id = ?4
            RETURNING tabs_window_count AS count, tabs_window_start AS start`,
          nowMillis,
          windowMillis,
          deviceId,
          user.id,
        ),
      ).pipe(
        Effect.map(
          Option.match({
            onNone: () => ({ count: 0, endsAt: nowMillis + windowMillis }),
            onSome: ({ count, start }) => ({ count, endsAt: start + windowMillis }),
          }),
        ),
        provide,
      );
    }),
  });
});

export const layer: Layer.Layer<OpenTabsRepo, never, D1Database.Database> =
  Layer.effect(OpenTabsRepo)(make);

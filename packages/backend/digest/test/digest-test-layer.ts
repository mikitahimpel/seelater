import * as LinksRepo from "@seelater/backend-links/links-repo";
import * as D1Database from "@seelater/backend-platform/d1-database";
import * as Testing from "@seelater/backend-platform/testing";
import * as CommandsRepo from "@seelater/backend-tabs/commands-repo";
import * as DevicesRepo from "@seelater/backend-tabs/devices-repo";
import * as OpenTabsRepo from "@seelater/backend-tabs/open-tabs-repo";
import type * as SeeLaterConfig from "@seelater/backend-platform/seelater-config";
import * as Device from "@seelater/contracts-domain/device";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as DigestsRepo from "../src/digests-repo.ts";

export const zen = Device.DeviceId.make("device-zen");
export const iphone = Device.DeviceId.make("device-iphone");
export const memberZen = Device.DeviceId.make("device-member-zen");

export const layerDatabase: Layer.Layer<D1Database.Database> = Layer.effectDiscard(
  Effect.gen(function* () {
    const db = yield* D1Database.Database;
    yield* db.batch([
      D1Database.sql`INSERT INTO devices (user_id, id, name, kind, mode)
        VALUES ('owner', ${zen}, 'Synthetic Zen', 'zen', 'control')`,
      D1Database.sql`INSERT INTO devices (user_id, id, name, kind, mode)
        VALUES ('owner', ${iphone}, 'Synthetic iPhone', 'ios', 'control')`,
      D1Database.sql`INSERT INTO devices (user_id, id, name, kind, mode)
        VALUES (${Testing.member.id}, ${memberZen}, 'Synthetic member Zen', 'zen', 'control')`,
    ]);
  }).pipe(Effect.orDie),
).pipe(Layer.provideMerge(Testing.layerDatabase));

export const inTouch = (deviceId: Device.DeviceId, userId: string = Testing.owner.id) =>
  Effect.gen(function* () {
    const db = yield* D1Database.Database;
    const now = DateTime.formatIso(yield* DateTime.now);
    yield* db.run(
      D1Database.sql`INSERT INTO api_tokens (id, user_id, device_id, hash, last_used_at)
        VALUES (${`token-${deviceId}`}, ${userId}, ${deviceId}, ${`hash-${deviceId}`}, ${now})
        ON CONFLICT (id) DO UPDATE SET last_used_at = excluded.last_used_at`,
    );
  }).pipe(Effect.orDie);

export const layer = (config: Partial<SeeLaterConfig.SeeLaterConfig["Service"]> = {}) =>
  Layer.mergeAll(
    DigestsRepo.layer,
    LinksRepo.layer,
    DevicesRepo.layer,
    OpenTabsRepo.layer,
    CommandsRepo.layer,
  ).pipe(
    Layer.provideMerge(
      Layer.mergeAll(
        layerDatabase,
        Testing.layerEnrichmentQueue,
        Testing.layerKv,
        Testing.layerLinkEvents,
        Testing.layerCurrentUser(),
        Testing.layerSeeLaterConfig(config),
      ),
    ),
  );

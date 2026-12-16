import * as Api from "@seelater/contracts-api/api";
import * as Security from "@seelater/contracts-api/security";
import * as Device from "@seelater/contracts-domain/device";
import * as Tab from "@seelater/contracts-domain/tab";
import { Context, Effect, Layer, Option, Redacted, Ref } from "effect";
import { HttpClient, HttpClientRequest } from "effect/http";
import { HttpApiClient, HttpApiMiddleware } from "effect/http-api";
import * as CloudTabsReader from "@seelater/mac-agent-cloud-tabs/cloud-tabs-reader";
import * as DeviceMap from "./device-map.ts";

export interface ApiConfig {
  readonly baseUrl: string;
  readonly deviceToken: Redacted.Redacted<string>;
}

const makeClient = (config: ApiConfig) =>
  Effect.gen(function* () {
    const httpClient = (yield* HttpClient.HttpClient).pipe(
      HttpClient.mapRequest(HttpClientRequest.prependUrl(config.baseUrl)),
    );
    return yield* HttpApiClient.makeWith(Api.SeeLaterApi, { httpClient }).pipe(
      Effect.provide(
        HttpApiMiddleware.layerClient(Security.Authorization, ({ next, request }) =>
          next(HttpClientRequest.bearerToken(request, Redacted.value(config.deviceToken))),
        ),
      ),
    );
  });

export class SeeLaterClient extends Context.Service<
  SeeLaterClient,
  Effect.Success<ReturnType<typeof makeClient>>
>()("@seelater/mac-agent/SeeLaterClient") {}

export const clientLayer = (
  config: ApiConfig,
): Layer.Layer<SeeLaterClient, never, HttpClient.HttpClient> =>
  Layer.effect(SeeLaterClient, makeClient(config));

export interface PostResult {
  readonly registered: ReadonlyArray<string>;
  readonly posted: ReadonlyArray<string>;
  readonly skipped: ReadonlyArray<string>;
}

const fallbackName = (cloudDeviceId: string) => `iCloud device ${cloudDeviceId.slice(0, 8)}`;

export const deviceName = (device: CloudTabsReader.CloudDevice): string => {
  const name = (device.name ?? "").trim().slice(0, 100).trim();
  return name === "" ? fallbackName(device.snapshot.deviceId) : name;
};

export const fingerprint = (snapshot: Tab.TabsSnapshot): string =>
  JSON.stringify(snapshot.tabs.map((tab) => [tab.url, tab.title]));

const make = Effect.gen(function* () {
  const client = yield* SeeLaterClient;
  const devices = yield* DeviceMap.DeviceMap;
  const lastPosted = yield* Ref.make(new Map<string, string>());

  const resolve = (device: CloudTabsReader.CloudDevice) => {
    const cloudId = device.snapshot.deviceId;
    return Effect.flatMap(
      devices.get(cloudId),
      Option.match({
        onSome: (id) => Effect.succeed({ id, registered: false }),
        onNone: () =>
          client.devices.register({ payload: { name: deviceName(device), kind: "ios" } }).pipe(
            Effect.tap((registered) => devices.set(cloudId, registered.id)),
            Effect.tap((registered) =>
              Effect.logInfo("Registered iCloud device").pipe(
                Effect.annotateLogs({ cloudDeviceId: cloudId, deviceId: registered.id }),
              ),
            ),
            Effect.map((registered) => ({ id: registered.id, registered: true })),
          ),
      }),
    );
  };

  const report = (id: Device.DeviceId, snapshot: Tab.TabsSnapshot) =>
    client.tabs.report({
      params: { id },
      payload: { takenAt: snapshot.takenAt, tabs: snapshot.tabs },
    });

  const postOne = (device: CloudTabsReader.CloudDevice) =>
    Effect.gen(function* () {
      const cloudId = device.snapshot.deviceId;
      const print = fingerprint(device.snapshot);
      const { id, registered } = yield* resolve(device);
      if (!registered && (yield* Ref.get(lastPosted)).get(cloudId) === print) {
        return { cloudId, registered, outcome: "skipped" as const };
      }
      yield* report(id, device.snapshot).pipe(
        Effect.tapError((error) =>
          error._tag === "NotFound" ? devices.remove(cloudId) : Effect.void,
        ),
      );
      yield* Ref.update(lastPosted, (map) => new Map(map).set(cloudId, print));
      return { cloudId, registered, outcome: "posted" as const };
    });

  return {
    post: (cloudDevices: ReadonlyArray<CloudTabsReader.CloudDevice>) =>
      Effect.map(Effect.forEach(cloudDevices, postOne), (results): PostResult => ({
        registered: results.filter((r) => r.registered).map((r) => r.cloudId),
        posted: results.filter((r) => r.outcome === "posted").map((r) => r.cloudId),
        skipped: results.filter((r) => r.outcome === "skipped").map((r) => r.cloudId),
      })),
  };
});

export class SnapshotPoster extends Context.Service<SnapshotPoster, Effect.Success<typeof make>>()(
  "@seelater/mac-agent/SnapshotPoster",
) {}

export const layer: Layer.Layer<SnapshotPoster, never, SeeLaterClient | DeviceMap.DeviceMap> =
  Layer.effect(SnapshotPoster, make);

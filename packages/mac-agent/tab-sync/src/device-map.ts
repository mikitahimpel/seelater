import * as Device from "@seelater/contracts-domain/device";
import { Config, Context, Effect, FileSystem, Layer, Option, Ref, Schema } from "effect";
import { homedir } from "node:os";
import { dirname, join } from "node:path";

export const defaultPath = (home: string): string =>
  join(home, "Library/Application Support/stash-mac-agent/state.json");

export const pathEnvVar = "STASH_STATE_FILE";

export class DeviceMapError extends Schema.TaggedError<DeviceMapError>()("DeviceMapError", {
  path: Schema.String,
  message: Schema.String,
}) {}

export class DeviceMap extends Context.Service<
  DeviceMap,
  {
    readonly get: (cloudDeviceId: string) => Effect.Effect<Option.Option<Device.DeviceId>>;
    readonly set: (
      cloudDeviceId: string,
      deviceId: Device.DeviceId,
    ) => Effect.Effect<void, DeviceMapError>;
    readonly remove: (cloudDeviceId: string) => Effect.Effect<void, DeviceMapError>;
  }
>()("@seelater/mac-agent/DeviceMap") {}

const State = Schema.Struct({
  devices: Schema.Record(Schema.String, Device.DeviceId),
});
type State = typeof State.Type;

const StateJson = Schema.fromJsonString(State);
const decodeState = Schema.decodeUnknownEffect(StateJson);
const encodeState = Schema.encodeEffect(StateJson);

const empty: State = { devices: {} };

const without = (devices: State["devices"], id: string): State["devices"] =>
  Object.fromEntries(Object.entries(devices).filter(([key]) => key !== id));

export const layerMemory = (initial: State["devices"] = {}): Layer.Layer<DeviceMap> =>
  Layer.effect(
    DeviceMap,
    Effect.gen(function* () {
      const ref = yield* Ref.make<State["devices"]>(initial);
      return {
        get: (id) => Effect.map(Ref.get(ref), (devices) => Option.fromNullishOr(devices[id])),
        set: (id, deviceId) => Ref.update(ref, (devices) => ({ ...devices, [id]: deviceId })),
        remove: (id) => Ref.update(ref, (devices) => without(devices, id)),
      };
    }),
  );

export const layer = (
  path: string,
): Layer.Layer<DeviceMap, DeviceMapError, FileSystem.FileSystem> =>
  Layer.effect(
    DeviceMap,
    Effect.gen(function* () {
      const fs = yield* FileSystem.FileSystem;
      const fail = (error: unknown) => new DeviceMapError({ path, message: String(error) });

      const initial = yield* fs.exists(path).pipe(
        Effect.flatMap((exists) =>
          exists ? Effect.flatMap(fs.readFileString(path), decodeState) : Effect.succeed(empty),
        ),
        Effect.mapError(fail),
      );
      const ref = yield* Ref.make(initial.devices);

      const save = (devices: State["devices"]) =>
        Effect.gen(function* () {
          const json = yield* encodeState({ devices });
          const tmp = `${path}.tmp`;
          yield* fs.makeDirectory(dirname(path), { recursive: true });
          yield* fs.writeFileString(tmp, `${json}\n`);
          yield* fs.rename(tmp, path);
          yield* Ref.set(ref, devices);
        }).pipe(Effect.mapError(fail));

      return {
        get: (id) => Effect.map(Ref.get(ref), (devices) => Option.fromNullishOr(devices[id])),
        set: (id, deviceId) =>
          Effect.flatMap(Ref.get(ref), (devices) => save({ ...devices, [id]: deviceId })),
        remove: (id) => Effect.flatMap(Ref.get(ref), (devices) => save(without(devices, id))),
      };
    }),
  );

export const layerConfig: Layer.Layer<
  DeviceMap,
  DeviceMapError | Config.ConfigError,
  FileSystem.FileSystem
> = Layer.unwrap(
  Effect.map(Config.String(pathEnvVar).pipe(Config.withDefault(defaultPath(homedir()))), layer),
);

import { Config, Context, Effect, FileSystem, Layer, Stream } from "effect";
import { homedir } from "node:os";
import { basename, dirname } from "node:path";
import * as CloudTabsReader from "./cloud-tabs-reader.ts";

export class CloudTabsWatcher extends Context.Service<
  CloudTabsWatcher,
  {
    readonly changes: Stream.Stream<void>;
  }
>()("@seelater/mac-agent/CloudTabsWatcher") {}

export const isDatabaseFile = (dbPath: string, path: string): boolean =>
  basename(path).startsWith(basename(dbPath));

export const make = (dbPath: string) =>
  Effect.gen(function* () {
    const fs = yield* FileSystem.FileSystem;
    return CloudTabsWatcher.of({
      changes: fs.watch(dirname(dbPath)).pipe(
        Stream.filter((event) => isDatabaseFile(dbPath, event.path)),
        Stream.as(undefined),
        Stream.catchCause((cause) =>
          Stream.fromEffect(
            Effect.logWarning("Watching iCloud Tabs failed; polling only", cause),
          ).pipe(Stream.drain),
        ),
      ),
    });
  });

export const layer = (
  dbPath: string,
): Layer.Layer<CloudTabsWatcher, never, FileSystem.FileSystem> =>
  Layer.effect(CloudTabsWatcher, make(dbPath));

export const layerConfig: Layer.Layer<CloudTabsWatcher, Config.ConfigError, FileSystem.FileSystem> =
  Layer.effect(
    CloudTabsWatcher,
    Effect.gen(function* () {
      const path = yield* Config.String(CloudTabsReader.pathEnvVar).pipe(
        Config.withDefault(CloudTabsReader.defaultPath(homedir())),
      );
      return yield* make(path);
    }),
  );

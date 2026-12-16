import { NodeFileSystem, NodeHttpClient, NodeRuntime } from "@effect/platform-node";
import { Config, Duration, Effect, Layer } from "effect";
import * as CloudTabsReader from "@seelater/mac-agent-cloud-tabs/cloud-tabs-reader";
import * as CloudTabsWatcher from "@seelater/mac-agent-cloud-tabs/cloud-tabs-watcher";
import * as DeviceMap from "@seelater/mac-agent-tab-sync/device-map";
import * as PostSnapshots from "@seelater/mac-agent-tab-sync/post-snapshots";
import * as SyncLoop from "@seelater/mac-agent-tab-sync/sync-loop";

const ApiConfig = Config.all({
  baseUrl: Config.String("STASH_API_URL"),
  deviceToken: Config.Redacted("STASH_DEVICE_TOKEN"),
});

const PollInterval = Config.Duration("STASH_POLL_INTERVAL").pipe(
  Config.withDefault(Duration.minutes(15)),
);

const PosterLive = PostSnapshots.layer.pipe(
  Layer.provide(
    Layer.unwrap(Effect.map(ApiConfig, PostSnapshots.clientLayer)).pipe(
      Layer.provide(NodeHttpClient.layerUndici),
    ),
  ),
  Layer.provide(DeviceMap.layerConfig.pipe(Layer.provide(NodeFileSystem.layer))),
);

const program = Effect.gen(function* () {
  const interval = yield* PollInterval;
  yield* Effect.logInfo("mac-agent started").pipe(
    Effect.annotateLogs({ interval: Duration.format(interval) }),
  );
  return yield* SyncLoop.watchLoop(interval);
});

if (import.meta.main) {
  program.pipe(
    Effect.provide(
      Layer.mergeAll(
        PosterLive,
        CloudTabsReader.layerConfig,
        CloudTabsWatcher.layerConfig.pipe(Layer.provide(NodeFileSystem.layer)),
      ),
    ),
    NodeRuntime.runMain,
  );
}

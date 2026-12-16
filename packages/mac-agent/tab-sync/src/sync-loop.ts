import * as CloudTabsReader from "@seelater/mac-agent-cloud-tabs/cloud-tabs-reader";
import * as CloudTabsWatcher from "@seelater/mac-agent-cloud-tabs/cloud-tabs-watcher";
import { Duration, Effect, Stream } from "effect";
import * as PostSnapshots from "./post-snapshots.ts";

export const tick = Effect.gen(function* () {
  const devices = yield* CloudTabsReader.CloudTabsReader.use((reader) => reader.read);
  const result = yield* PostSnapshots.SnapshotPoster.use((poster) => poster.post(devices));
  yield* Effect.logInfo("Posted iCloud tabs").pipe(
    Effect.annotateLogs({
      devices: devices.length,
      registered: result.registered.length,
      posted: result.posted.length,
      skipped: result.skipped.length,
    }),
  );
  return result;
}).pipe(
  Effect.tapCause((cause) => Effect.logError("Posting iCloud tabs failed", cause)),
  Effect.option,
);

export const defaultDebounce: Duration.Input = "2 seconds";

export const loop = (
  interval: Duration.Input,
  changes: Stream.Stream<void> = Stream.empty,
  debounce: Duration.Input = defaultDebounce,
) =>
  Stream.mergeAll(
    [
      Stream.make(undefined),
      Stream.tick(interval).pipe(Stream.drop(1)),
      changes.pipe(Stream.debounce(debounce)),
    ],
    { concurrency: "unbounded" },
  ).pipe(
    Stream.runForEach(() => tick),
    Effect.andThen(Effect.never),
  );

export const watchLoop = (interval: Duration.Input) =>
  CloudTabsWatcher.CloudTabsWatcher.use((watcher) => loop(interval, watcher.changes));

import * as Link from "@seelater/contracts-domain/link";
import * as Alarms from "@seelater/ext-platform/browser-alarms";
import type { BrowserError } from "@seelater/ext-platform/browser-error";
import * as Storage from "@seelater/ext-platform/browser-storage";
import type * as SeeLaterApiClient from "@seelater/ext-platform/seelater-api-client";
import * as Effect from "effect/Effect";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";
import * as Semaphore from "effect/Semaphore";
import * as SaveLink from "./save-link.ts";

export const storageKey = "stash/capture/retry-queue";

export const alarmName = "stash/capture/retry";

export const maxSize = 500;

const Stored = Schema.Array(Link.SaveLinkInput);
const decode = Schema.decodeUnknownOption(Stored);

export interface RetryQueue {
  readonly add: (input: Link.SaveLinkInput) => Effect.Effect<void, BrowserError>;
  readonly schedule: (seconds: number) => Effect.Effect<void, BrowserError>;
  readonly flush: Effect.Effect<void, BrowserError, SeeLaterApiClient.SeeLaterApiClient>;
  readonly items: Effect.Effect<ReadonlyArray<Link.SaveLinkInput>, BrowserError>;
}

export const make: Effect.Effect<RetryQueue, never, Storage.Storage | Alarms.Alarms> = Effect.gen(
  function* () {
    const storage = yield* Storage.Storage;
    const alarms = yield* Alarms.Alarms;
    const lock = yield* Semaphore.make(1);

    const items = Effect.map(storage.get(storageKey), (stored) =>
      Option.getOrElse(Option.flatMap(stored, decode), () => []),
    );
    const store = (links: ReadonlyArray<Link.SaveLinkInput>) =>
      links.length === 0 ? storage.remove(storageKey) : storage.set(storageKey, links);
    const schedule = (seconds: number) =>
      alarms.create(alarmName, {
        delayInMinutes: Math.max(seconds, SaveLink.minRetrySeconds) / 60,
      });

    const add = (input: Link.SaveLinkInput) =>
      lock.withPermit(
        Effect.flatMap(items, (queued) =>
          store([...queued.filter((link) => link.url !== input.url), input].slice(-maxSize)),
        ),
      );

    const flush = lock.withPermit(
      Effect.gen(function* () {
        const remaining = [...(yield* items)];
        while (remaining.length > 0) {
          const result = yield* SaveLink.save(remaining[0]!);
          if (result._tag === "Retry") return yield* schedule(result.afterSeconds);
          if (result._tag === "NeedsSetup") return;
          remaining.shift();
          yield* store(remaining);
        }
        yield* alarms.clear(alarmName);
      }),
    );

    return { add, schedule, flush, items };
  },
);

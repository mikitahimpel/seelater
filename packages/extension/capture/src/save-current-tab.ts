import * as Link from "@seelater/contracts-domain/link";
import type * as Space from "@seelater/contracts-domain/space";
import type { BrowserError } from "@seelater/ext-platform/browser-error";
import * as ToolbarAction from "@seelater/ext-platform/browser-action";
import * as Alarms from "@seelater/ext-platform/browser-alarms";
import * as Commands from "@seelater/ext-platform/browser-commands";
import * as Spaces from "@seelater/ext-platform/browser-spaces";
import * as Storage from "@seelater/ext-platform/browser-storage";
import * as Tabs from "@seelater/ext-platform/browser-tabs";
import * as ExtensionConfig from "@seelater/ext-platform/extension-config";
import type * as SeeLaterApiClient from "@seelater/ext-platform/seelater-api-client";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";
import * as Semaphore from "effect/Semaphore";
import * as Stream from "effect/Stream";
import * as CaptureBadge from "./capture-badge.ts";
import * as RetryQueue from "./retry-queue.ts";
import * as SaveLink from "./save-link.ts";

export const commandName = "save-current-tab";

const decodeUrl = Schema.decodeUnknownOption(Link.Url);
const decodeTitle = Schema.decodeUnknownOption(Link.LinkTitle);

export const toInput = (
  tab: Tabs.Tab,
  space: Option.Option<Space.Space> = Option.none(),
): Option.Option<Link.SaveLinkInput> =>
  Option.map(decodeUrl(tab.url), (url) => ({
    url,
    ...Option.match(decodeTitle(tab.title?.trim().slice(0, 1000)), {
      onNone: () => ({}),
      onSome: (title) => ({ title }),
    }),
    ...Option.match(space, { onNone: () => ({}), onSome: (it) => ({ space: it }) }),
  }));

export const currentInput: Effect.Effect<
  Option.Option<Link.SaveLinkInput>,
  BrowserError,
  Tabs.Tabs | Spaces.SpaceOf
> = Effect.gen(function* () {
  const current = yield* (yield* Tabs.Tabs).current;
  if (Option.isNone(current)) return Option.none();
  const space = yield* (yield* Spaces.SpaceOf).of(current.value);
  return toInput(current.value, space);
});

export const saveCurrentTab = (
  queue: RetryQueue.RetryQueue,
): Effect.Effect<
  CaptureBadge.State,
  never,
  Tabs.Tabs | Spaces.SpaceOf | SeeLaterApiClient.SeeLaterApiClient
> =>
  Effect.gen(function* () {
    const input = yield* currentInput;
    if (Option.isNone(input)) return { _tag: "Unsupported" } as const;
    const result = yield* SaveLink.save(input.value);
    switch (result._tag) {
      case "Saved":
        return { _tag: "Saved" } as const;
      case "Rejected":
        return { _tag: "Failed" } as const;
      case "NeedsSetup":
        yield* queue.add(input.value);
        return { _tag: "NeedsSetup" } as const;
      case "Retry":
        yield* queue.add(input.value);
        yield* queue.schedule(result.afterSeconds);
        return { _tag: result.reason, retryInSeconds: result.afterSeconds } as const;
    }
  }).pipe(
    Effect.catchTag("BrowserError", (error) =>
      Effect.as(Effect.logWarning("capture: browser call failed", error.api), {
        _tag: "Failed",
      } as const),
    ),
  );

export const layer: Layer.Layer<
  never,
  never,
  | Tabs.Tabs
  | Spaces.SpaceOf
  | Storage.Storage
  | Alarms.Alarms
  | Commands.Commands
  | ToolbarAction.ToolbarAction
  | SeeLaterApiClient.SeeLaterApiClient
> = Layer.effectDiscard(
  Effect.gen(function* () {
    const queue = yield* RetryQueue.make;
    const badge = yield* CaptureBadge.make;
    const commands = yield* Commands.Commands;
    const action = yield* ToolbarAction.ToolbarAction;
    const alarms = yield* Alarms.Alarms;
    const storage = yield* Storage.Storage;

    const flush = queue.flush.pipe(Effect.ignore({ log: "Warn" }));
    const lock = yield* Semaphore.make(1);
    const save = lock.withPermit(
      Effect.gen(function* () {
        yield* badge.show({ _tag: "Saving" });
        const state = yield* saveCurrentTab(queue);
        yield* badge.show(state);
        if (state._tag === "Saved") yield* flush;
      }),
    );

    const listen = <A, R>(events: Stream.Stream<A>, run: Effect.Effect<void, never, R>) =>
      Effect.forkScoped(
        Stream.runForEach(events, () => run),
        { startImmediately: true },
      );
    yield* listen(
      Stream.filter(commands.triggered, (name) => name === commandName),
      save,
    );
    yield* listen(action.clicked, save);
    yield* listen(
      Stream.filter(alarms.fired, (alarm) => alarm.name === RetryQueue.alarmName),
      flush,
    );
    yield* listen(
      Stream.filter(storage.changes, (change) => change.key === ExtensionConfig.storageKey),
      flush,
    );
    yield* Effect.forkScoped(flush, { startImmediately: true });
  }),
);

import * as LinksGroup from "@seelater/contracts-api/links";
import type * as Link from "@seelater/contracts-domain/link";
import type { BrowserError } from "@seelater/ext-platform/browser-error";
import * as Commands from "@seelater/ext-platform/browser-commands";
import * as Spaces from "@seelater/ext-platform/browser-spaces";
import * as Storage from "@seelater/ext-platform/browser-storage";
import * as Tabs from "@seelater/ext-platform/browser-tabs";
import * as Windows from "@seelater/ext-platform/browser-windows";
import * as Workspaces from "@seelater/ext-platform/browser-workspaces";
import * as SeeLaterApiClient from "@seelater/ext-platform/seelater-api-client";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";
import * as Stream from "effect/Stream";
import * as SaveCurrentTab from "./save-current-tab.ts";
import * as SaveLink from "./save-link.ts";

export const commandName = "save-all-and-close";

export const targetStorageKey = "stash/capture/save-all-and-close";

export const popupSize = { width: 400, height: 320 } as const;

export const Target = Schema.Struct({
  windowId: Schema.Int,
  workspace: Schema.optionalKey(Schema.Struct({ id: Schema.String, name: Schema.String })),
});
export type Target = typeof Target.Type;

const decodeTarget = Schema.decodeUnknownOption(Target);

export interface Entry {
  readonly tab: Tabs.Tab;
  readonly input: Link.SaveLinkInput;
}

export interface Plan {
  readonly target: Target;
  readonly entries: ReadonlyArray<Entry>;
  readonly skipped: ReadonlyArray<Tabs.Tab>;
}

export type Problem = "RateLimited" | "Offline" | "NeedsSetup" | "Rejected" | "CloseFailed";

export interface Outcome {
  readonly closed: number;
  readonly kept: number;
  readonly skipped: number;
  readonly problem: Problem | null;
}

export const plan = (
  target: Target,
): Effect.Effect<Plan, BrowserError, Tabs.Tabs | Workspaces.Workspaces | Spaces.SpaceOf> =>
  Effect.gen(function* () {
    const tabs = yield* Tabs.Tabs;
    const all = yield* Option.match(Option.fromUndefinedOr(target.workspace), {
      onNone: () => tabs.query({ windowId: target.windowId, hidden: false }),
      onSome: (workspace) =>
        Effect.gen(function* () {
          const ids = new Set(yield* (yield* Workspaces.Workspaces).tabIds(workspace));
          const inWindow = yield* tabs.query({ windowId: target.windowId });
          return inWindow.filter((tab) => ids.has(tab.id));
        }),
    });
    const spaces = yield* (yield* Spaces.SpaceOf).spaces(all);
    const entries: Array<Entry> = [];
    const skipped: Array<Tabs.Tab> = [];
    for (const tab of all) {
      const space = Option.fromUndefinedOr(spaces.get(tab.id));
      const input = tab.pinned ? Option.none() : SaveCurrentTab.toInput(tab, space);
      if (Option.isSome(input)) entries.push({ tab, input: input.value });
      else skipped.push(tab);
    }
    return { target, entries, skipped };
  });

const batches = (
  entries: ReadonlyArray<Entry>,
): ReadonlyArray<ReadonlyArray<Link.SaveLinkInput>> => {
  const unique = entries
    .map((entry) => entry.input)
    .filter((input, index, all) => all.findIndex((it) => it.url === input.url) === index);
  const result: Array<ReadonlyArray<Link.SaveLinkInput>> = [];
  for (let start = 0; start < unique.length; start += LinksGroup.maxBatchSize)
    result.push(unique.slice(start, start + LinksGroup.maxBatchSize));
  return result;
};

export const run = (
  plan: Plan,
): Effect.Effect<Outcome, never, Tabs.Tabs | SeeLaterApiClient.SeeLaterApiClient> =>
  Effect.gen(function* () {
    const client = yield* SeeLaterApiClient.SeeLaterApiClient;
    const tabs = yield* Tabs.Tabs;
    const saved = new Set<string>();
    let problem: Problem | null = null;

    for (const links of batches(plan.entries)) {
      const result = yield* client.links.saveBatch({ payload: { links } }).pipe(
        Effect.map((response) => ({ _tag: "Saved", links: response.links }) as const),
        Effect.catch((error) =>
          Effect.as(
            Effect.logWarning("capture: POST /links/batch failed", error._tag),
            SaveLink.classify(error),
          ),
        ),
      );
      if (result._tag === "Saved") {
        for (const link of result.links) saved.add(link.url);
        continue;
      }
      problem = result._tag === "Retry" ? result.reason : result._tag;
      if (result._tag !== "Rejected") break;
    }

    const confirmed = plan.entries.filter((entry) => saved.has(entry.input.url));
    const closed = yield* Effect.gen(function* () {
      if (confirmed.length === 0) return 0;
      const open = new Set(
        (yield* tabs.query({ windowId: plan.target.windowId })).map((t) => t.id),
      );
      const ids = confirmed.map((entry) => entry.tab.id).filter((id) => open.has(id));
      if (plan.skipped.length === 0 && confirmed.length === plan.entries.length)
        yield* tabs.createBlank(plan.target.windowId);
      yield* tabs.remove(ids);
      return ids.length;
    }).pipe(
      Effect.catchTag("BrowserError", (error) =>
        Effect.as(Effect.logWarning("capture: closing saved tabs failed", error.api), null),
      ),
    );

    return {
      closed: closed ?? 0,
      kept: plan.entries.length - confirmed.length,
      skipped: plan.skipped.length,
      problem: closed === null ? "CloseFailed" : problem,
    };
  });

const storedTarget = Effect.flatMap(Storage.Storage, (storage) =>
  Effect.map(storage.get(targetStorageKey), Option.flatMap(decodeTarget)),
);

export const pending: Effect.Effect<
  Option.Option<Plan>,
  BrowserError,
  Storage.Storage | Tabs.Tabs | Workspaces.Workspaces | Spaces.SpaceOf
> = Effect.flatMap(storedTarget, (target) =>
  Option.match(target, {
    onNone: () => Effect.succeedNone,
    onSome: (it) => Effect.map(plan(it), Option.some),
  }),
);

export const confirm: Effect.Effect<
  Option.Option<Outcome>,
  BrowserError,
  | Storage.Storage
  | Tabs.Tabs
  | Workspaces.Workspaces
  | Spaces.SpaceOf
  | SeeLaterApiClient.SeeLaterApiClient
> = Effect.gen(function* () {
  const current = yield* pending;
  if (Option.isNone(current)) return Option.none();
  yield* (yield* Storage.Storage).remove(targetStorageKey);
  return Option.some(yield* run(current.value));
});

export const dismiss: Effect.Effect<void, BrowserError, Storage.Storage | Windows.Windows> =
  Effect.gen(function* () {
    yield* (yield* Storage.Storage).remove(targetStorageKey);
    const windows = yield* Windows.Windows;
    const popup = yield* windows.current;
    if (Option.isSome(popup)) yield* windows.remove(popup.value.id);
  });

export const layer = (options: {
  readonly confirmPage: string;
}): Layer.Layer<
  never,
  never,
  Commands.Commands | Windows.Windows | Workspaces.Workspaces | Storage.Storage
> =>
  Layer.effectDiscard(
    Effect.gen(function* () {
      const commands = yield* Commands.Commands;
      const windows = yield* Windows.Windows;
      const workspaces = yield* Workspaces.Workspaces;
      const storage = yield* Storage.Storage;

      const ask = Effect.gen(function* () {
        const window = yield* windows.lastFocused;
        if (Option.isNone(window)) return;
        const workspace = yield* workspaces.current;
        const target: Target = Option.match(workspace, {
          onNone: () => ({ windowId: window.value.id }),
          onSome: (it) => ({ windowId: window.value.id, workspace: { id: it.id, name: it.name } }),
        });
        yield* storage.set(targetStorageKey, target);
        yield* windows.openPopup(options.confirmPage, popupSize);
      }).pipe(Effect.ignore({ log: "Warn" }));

      yield* Effect.forkScoped(
        Stream.runForEach(
          Stream.filter(commands.triggered, (name) => name === commandName),
          () => ask,
        ),
        { startImmediately: true },
      );
    }),
  );

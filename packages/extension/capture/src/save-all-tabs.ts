import type * as Link from "@seelater/contracts-domain/link";
import * as Spaces from "@seelater/ext-platform/browser-spaces";
import * as Tabs from "@seelater/ext-platform/browser-tabs";
import type * as Workspaces from "@seelater/ext-platform/browser-workspaces";
import * as SeeLaterApiClient from "@seelater/ext-platform/seelater-api-client";
import * as Effect from "effect/Effect";
import * as Option from "effect/Option";
import * as SaveAllAndClose from "./save-all-and-close.ts";
import * as SaveCurrentTab from "./save-current-tab.ts";
import * as SaveLink from "./save-link.ts";

export const saveConcurrency = 4;

export type Problem = "RateLimited" | "Offline" | "NeedsSetup" | "Rejected";

export interface Saved {
  readonly total: number;
  readonly urls: ReadonlyArray<string>;
  readonly created: ReadonlyArray<Link.LinkId>;
  readonly problem: Problem | null;
}

const currentWindowInputs = Effect.gen(function* () {
  const current = yield* (yield* Tabs.Tabs).current;
  if (Option.isNone(current)) return [];
  const plan = yield* SaveAllAndClose.plan({ windowId: current.value.windowId });
  return plan.entries
    .map((entry) => entry.input)
    .filter((input, index, all) => all.findIndex((it) => it.url === input.url) === index);
});

export const count: Effect.Effect<
  number,
  never,
  Tabs.Tabs | Workspaces.Workspaces | Spaces.SpaceOf
> = Effect.map(currentWindowInputs, (inputs) => inputs.length).pipe(Effect.orElseSucceed(() => 0));

const saveInputs = (
  inputs: ReadonlyArray<Link.SaveLinkInput>,
): Effect.Effect<Saved, never, SeeLaterApiClient.SeeLaterApiClient> =>
  Effect.gen(function* () {
    const client = yield* SeeLaterApiClient.SeeLaterApiClient;
    const results = yield* Effect.forEach(
      inputs,
      (input) =>
        client.links.save({ payload: input }).pipe(
          Effect.map((link) => ({ _tag: "Saved", link }) as const),
          Effect.catch((error) => Effect.succeed(SaveLink.classify(error))),
        ),
      { concurrency: saveConcurrency },
    );
    const created: Array<Link.LinkId> = [];
    const urls: Array<string> = [];
    let problem: Problem | null = null;
    for (const result of results) {
      if (result._tag === "Saved") {
        urls.push(result.link.url);
        if (result.link.created) created.push(result.link.id);
      } else {
        problem = result._tag === "Retry" ? result.reason : result._tag;
      }
    }
    return { total: inputs.length, urls, created, problem };
  });

export const saveAll: Effect.Effect<
  Saved,
  never,
  Tabs.Tabs | Workspaces.Workspaces | Spaces.SpaceOf | SeeLaterApiClient.SeeLaterApiClient
> = Effect.flatMap(currentWindowInputs, saveInputs).pipe(
  Effect.catchTag("BrowserError", () =>
    Effect.succeed<Saved>({ total: 0, urls: [], created: [], problem: "Rejected" }),
  ),
);

export const saveTabsAndClose = (
  tabs: ReadonlyArray<Tabs.Tab>,
): Effect.Effect<Saved, never, Tabs.Tabs | Spaces.SpaceOf | SeeLaterApiClient.SeeLaterApiClient> =>
  Effect.gen(function* () {
    const spaces = yield* (yield* Spaces.SpaceOf).spaces(tabs);
    const inputs = tabs
      .flatMap((tab) =>
        Option.toArray(SaveCurrentTab.toInput(tab, Option.fromUndefinedOr(spaces.get(tab.id)))),
      )
      .filter((input, index, all) => all.findIndex((it) => it.url === input.url) === index);
    const saved = yield* saveInputs(inputs);
    const confirmed = new Set(saved.urls);
    const ids = tabs
      .filter((tab) => tab.url !== null && confirmed.has(tab.url))
      .map((tab) => tab.id);
    yield* (yield* Tabs.Tabs).remove(ids);
    return saved;
  }).pipe(
    Effect.catchTag("BrowserError", () =>
      Effect.succeed<Saved>({ total: 0, urls: [], created: [], problem: "Rejected" }),
    ),
  );

export const undo = (
  ids: ReadonlyArray<Link.LinkId>,
): Effect.Effect<boolean, never, SeeLaterApiClient.SeeLaterApiClient> =>
  Effect.gen(function* () {
    const client = yield* SeeLaterApiClient.SeeLaterApiClient;
    const results = yield* Effect.forEach(
      ids,
      (id) =>
        client.links.remove({ params: { id } }).pipe(
          Effect.as(true),
          Effect.catch((error) => Effect.succeed(error._tag === "NotFound")),
        ),
      { concurrency: saveConcurrency },
    );
    return results.every(Boolean);
  });

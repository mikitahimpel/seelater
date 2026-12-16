import type * as Link from "@seelater/contracts-domain/link";
import type * as Spaces from "@seelater/ext-platform/browser-spaces";
import * as Tabs from "@seelater/ext-platform/browser-tabs";
import type * as Workspaces from "@seelater/ext-platform/browser-workspaces";
import * as SeeLaterApiClient from "@seelater/ext-platform/seelater-api-client";
import * as Effect from "effect/Effect";
import * as Option from "effect/Option";
import * as SaveAllAndClose from "./save-all-and-close.ts";
import * as SaveLink from "./save-link.ts";

export const saveConcurrency = 4;

export type Problem = "RateLimited" | "Offline" | "NeedsSetup" | "Rejected";

export interface Saved {
  readonly total: number;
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

export const saveAll: Effect.Effect<
  Saved,
  never,
  Tabs.Tabs | Workspaces.Workspaces | Spaces.SpaceOf | SeeLaterApiClient.SeeLaterApiClient
> = Effect.gen(function* () {
  const inputs = yield* currentWindowInputs;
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
  let problem: Problem | null = null;
  for (const result of results) {
    if (result._tag === "Saved") {
      if (result.link.created) created.push(result.link.id);
    } else {
      problem = result._tag === "Retry" ? result.reason : result._tag;
    }
  }
  return { total: inputs.length, created, problem };
}).pipe(
  Effect.catchTag("BrowserError", () =>
    Effect.succeed<Saved>({ total: 0, created: [], problem: "Rejected" }),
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

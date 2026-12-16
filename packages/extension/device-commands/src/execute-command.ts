import type * as Command from "@seelater/contracts-domain/command";
import * as Spaces from "@seelater/ext-platform/browser-spaces";
import * as Tabs from "@seelater/ext-platform/browser-tabs";
import * as Effect from "effect/Effect";

export type Outcome = "done" | "failed";

const normalize = (url: string): string => {
  try {
    return new URL(url).href;
  } catch {
    return url;
  }
};

export const closeTab = (
  payload: Command.CloseTabPayload,
): Effect.Effect<Outcome, never, Tabs.Tabs> =>
  Effect.gen(function* () {
    const tabs = yield* Tabs.Tabs;
    const url = normalize(payload.url);
    const open = yield* tabs.query();
    const ids = open.filter((tab) => tab.url !== null && normalize(tab.url) === url);
    yield* tabs.remove(ids.map((tab) => tab.id));
    return "done" as const;
  }).pipe(
    Effect.catchTag("BrowserError", (error) =>
      Effect.as(Effect.logWarning("close-tab failed", error), "failed" as const),
    ),
  );

export const openUrl = (
  payload: Command.OpenUrlPayload,
): Effect.Effect<Outcome, never, Spaces.OpenInSpace> =>
  Effect.gen(function* () {
    const spaces = yield* Spaces.OpenInSpace;
    yield* spaces.open(payload.url, payload.space ?? null);
    return "done" as const;
  }).pipe(
    Effect.catchTag("BrowserError", (error) =>
      Effect.as(Effect.logWarning("open-url failed", error), "failed" as const),
    ),
  );

export const execute = (
  payload: Command.CommandPayload,
): Effect.Effect<Outcome, never, Tabs.Tabs | Spaces.OpenInSpace> => {
  switch (payload.kind) {
    case "close-tab":
      return closeTab(payload);
    case "open-url":
      return openUrl(payload);
  }
};

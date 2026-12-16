import type * as Link from "@stash/contracts-domain/link";
import * as SaveCurrentTab from "@stash/ext-capture/save-current-tab";
import type * as Spaces from "@stash/ext-platform/browser-spaces";
import type * as Tabs from "@stash/ext-platform/browser-tabs";
import * as StashApiClient from "@stash/ext-platform/stash-api-client";
import * as Duration from "effect/Duration";
import * as Effect from "effect/Effect";
import * as Option from "effect/Option";
import * as PopupLink from "./popup-link.ts";

export const watchInterval = Duration.seconds(2);

export const watchAttempts = 20;

export type SaveResult =
  | {
      readonly _tag: "Saved";
      readonly link: PopupLink.PopupLink;
      readonly created: boolean;
    }
  | { readonly _tag: "Failed"; readonly message: string };

export type UndoResult =
  | { readonly _tag: "Removed" }
  | { readonly _tag: "Failed"; readonly message: string };

const unreachable = "Could not reach Stash. Try again.";
const notConnected = "This browser is not connected to Stash.";

export const save: Effect.Effect<
  SaveResult,
  never,
  Tabs.Tabs | Spaces.SpaceOf | StashApiClient.StashApiClient
> = Effect.gen(function* () {
  const input = yield* SaveCurrentTab.currentInput;
  if (Option.isNone(input)) {
    return { _tag: "Failed", message: "Only http(s) pages can be saved to Stash." } as const;
  }
  const client = yield* StashApiClient.StashApiClient;
  const { created, ...link } = yield* client.links.save({ payload: input.value });
  return { _tag: "Saved", link: PopupLink.fromLink(link), created } as const;
}).pipe(
  Effect.catch((error) =>
    Effect.succeed<SaveResult>({
      _tag: "Failed",
      message:
        error._tag === "RateLimited"
          ? `Stash is rate limiting saves. Try again in ${error.retryAfterSeconds} s.`
          : error._tag === "Unauthorized" || error._tag === "ConfigError"
            ? notConnected
            : unreachable,
    }),
  ),
);

export const undo = (
  id: Link.LinkId,
): Effect.Effect<UndoResult, never, StashApiClient.StashApiClient> =>
  Effect.flatMap(StashApiClient.StashApiClient, (client) =>
    client.links.remove({ params: { id } }),
  ).pipe(
    Effect.as<UndoResult>({ _tag: "Removed" }),
    Effect.catch((error) =>
      Effect.succeed<UndoResult>(
        error._tag === "NotFound"
          ? { _tag: "Removed" }
          : {
              _tag: "Failed",
              message:
                error._tag === "Unauthorized" || error._tag === "ConfigError"
                  ? notConnected
                  : unreachable,
            },
      ),
    ),
  );

export const watch = (
  id: Link.LinkId,
  onUpdate: (link: PopupLink.PopupLink) => void,
): Effect.Effect<void, never, StashApiClient.StashApiClient> =>
  Effect.gen(function* () {
    const client = yield* StashApiClient.StashApiClient;
    for (let attempt = 0; attempt < watchAttempts; attempt++) {
      yield* Effect.sleep(watchInterval);
      const link = PopupLink.fromLink(yield* client.links.get({ params: { id } }));
      onUpdate(link);
      if (link.enriched) return;
    }
  }).pipe(Effect.ignore);

import type * as Link from "@seelater/contracts-domain/link";
import * as SaveCurrentTab from "@seelater/ext-capture/save-current-tab";
import type * as Spaces from "@seelater/ext-platform/browser-spaces";
import type * as Tabs from "@seelater/ext-platform/browser-tabs";
import * as SeeLaterApiClient from "@seelater/ext-platform/seelater-api-client";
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

const unreachable = "Could not reach SeeLater. Try again.";
const notConnected = "This browser is not connected to SeeLater.";

export const save: Effect.Effect<
  SaveResult,
  never,
  Tabs.Tabs | Spaces.SpaceOf | SeeLaterApiClient.SeeLaterApiClient
> = Effect.gen(function* () {
  const input = yield* SaveCurrentTab.currentInput;
  if (Option.isNone(input)) {
    return { _tag: "Failed", message: "Only http(s) pages can be saved to SeeLater." } as const;
  }
  const client = yield* SeeLaterApiClient.SeeLaterApiClient;
  const { created, ...link } = yield* client.links.save({ payload: input.value });
  return { _tag: "Saved", link: PopupLink.fromLink(link), created } as const;
}).pipe(
  Effect.catch((error) =>
    Effect.succeed<SaveResult>({
      _tag: "Failed",
      message:
        error._tag === "RateLimited"
          ? `SeeLater is rate limiting saves. Try again in ${error.retryAfterSeconds} s.`
          : error._tag === "Unauthorized" || error._tag === "ConfigError"
            ? notConnected
            : unreachable,
    }),
  ),
);

export const undo = (
  id: Link.LinkId,
): Effect.Effect<UndoResult, never, SeeLaterApiClient.SeeLaterApiClient> =>
  Effect.flatMap(SeeLaterApiClient.SeeLaterApiClient, (client) =>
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
): Effect.Effect<void, never, SeeLaterApiClient.SeeLaterApiClient> =>
  Effect.gen(function* () {
    const client = yield* SeeLaterApiClient.SeeLaterApiClient;
    for (let attempt = 0; attempt < watchAttempts; attempt++) {
      yield* Effect.sleep(watchInterval);
      const link = PopupLink.fromLink(yield* client.links.get({ params: { id } }));
      onUpdate(link);
      if (link.enriched) return;
    }
  }).pipe(Effect.ignore);

import type * as Invite from "@stash/contracts-domain/invite";
import { StashApiClient } from "@stash/web-api-client/stash-api-client";
import type * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as Atom from "effect/reactivity/Atom";

export type InviteState =
  | { readonly state: "open"; readonly expiresAt: DateTime.Utc }
  | { readonly state: "closed" };

export const invite = Atom.family((token: Invite.InviteToken) =>
  StashApiClient.runtime.atom(
    Effect.gen(function* () {
      const client = yield* StashApiClient;
      return yield* client.invites.check({ payload: { token } }).pipe(
        Effect.map((open): InviteState => ({ state: "open", expiresAt: open.expiresAt })),
        Effect.catchTag("NotFound", () => Effect.succeed<InviteState>({ state: "closed" })),
      );
    }),
  ),
);

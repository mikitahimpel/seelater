import type * as Invite from "@seelater/contracts-domain/invite";
import { SeeLaterApiClient } from "@seelater/web-api-client/seelater-api-client";
import type * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as Atom from "effect/reactivity/Atom";

export type InviteState =
  | { readonly state: "open"; readonly expiresAt: DateTime.Utc }
  | { readonly state: "closed" };

export const invite = Atom.family((token: Invite.InviteToken) =>
  SeeLaterApiClient.runtime.atom(
    Effect.gen(function* () {
      const client = yield* SeeLaterApiClient;
      return yield* client.invites.check({ payload: { token } }).pipe(
        Effect.map((open): InviteState => ({ state: "open", expiresAt: open.expiresAt })),
        Effect.catchTag("NotFound", () => Effect.succeed<InviteState>({ state: "closed" })),
      );
    }),
  ),
);

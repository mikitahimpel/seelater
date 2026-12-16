import * as ServiceContext from "@seelater/backend-platform/service-context";
import * as Api from "@seelater/contracts-api/api";
import * as Errors from "@seelater/contracts-domain/errors";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as HttpApiBuilder from "effect/http-api/HttpApiBuilder";
import * as Option from "effect/Option";
import * as RequireOwner from "../members/require-owner.ts";
import * as UsersRepo from "../users-repo.ts";
import * as AcceptInvite from "./accept-invite.ts";
import * as CreateInvite from "./create-invite.ts";
import * as InvitesRepo from "./invites-repo.ts";

export const layer = HttpApiBuilder.group(Api.SeeLaterApi, "invites", (handlers) =>
  Effect.gen(function* () {
    const context = yield* ServiceContext.capture<InvitesRepo.InvitesRepo | UsersRepo.UsersRepo>();
    const withServices = Effect.provideContext(context);
    return handlers
      .handle("list", () =>
        Effect.gen(function* () {
          yield* RequireOwner.requireOwner;
          const repo = yield* InvitesRepo.InvitesRepo;
          return yield* repo.list;
        }).pipe(withServices, Effect.catchTag("DatabaseError", Effect.die)),
      )
      .handle("create", () =>
        CreateInvite.createInvite.pipe(withServices, Effect.catchTag("DatabaseError", Effect.die)),
      )
      .handle("revoke", ({ params }) =>
        Effect.gen(function* () {
          yield* RequireOwner.requireOwner;
          const repo = yield* InvitesRepo.InvitesRepo;
          const outcome = yield* repo.revoke(params.id, yield* DateTime.now);
          if (outcome === "missing") {
            return yield* new Errors.NotFound({ resource: "invite", id: params.id });
          }
          if (outcome === "accepted") {
            return yield* new Errors.Conflict({ message: "This invite was already accepted" });
          }
        }).pipe(withServices, Effect.catchTag("DatabaseError", Effect.die)),
      )
      .handle("check", ({ payload }) =>
        AcceptInvite.findOpenInvite(payload.token).pipe(
          withServices,
          Effect.catchTag("DatabaseError", Effect.die),
          Effect.flatMap(
            Option.match({
              onNone: () => Effect.fail(new Errors.NotFound({ resource: "invite", id: "token" })),
              onSome: (invite) => Effect.succeed({ expiresAt: invite.expiresAt }),
            }),
          ),
        ),
      );
  }),
);

import * as ServiceContext from "@seelater/backend-platform/service-context";
import type * as Blobs from "@seelater/backend-platform/blobs";
import type * as D1Database from "@seelater/backend-platform/d1-database";
import type * as LinkEvents from "@seelater/backend-platform/link-events";
import type * as Vectors from "@seelater/backend-platform/vectors";
import * as Api from "@seelater/contracts-api/api";
import * as Effect from "effect/Effect";
import * as HttpApiBuilder from "effect/http-api/HttpApiBuilder";
import type * as AiQuota from "../ai-quota.ts";
import * as UsersRepo from "../users-repo.ts";
import * as GetAccount from "./get-account.ts";
import * as RemoveMember from "./remove-member.ts";
import * as RequireOwner from "./require-owner.ts";

export const layer = HttpApiBuilder.group(Api.SeeLaterApi, "members", (handlers) =>
  Effect.gen(function* () {
    const context = yield* ServiceContext.capture<
      | UsersRepo.UsersRepo
      | AiQuota.AiQuota
      | D1Database.Database
      | Vectors.Vectors
      | Blobs.Blobs
      | LinkEvents.LinkEvents
    >();
    const withServices = Effect.provideContext(context);
    return handlers
      .handle("me", () =>
        GetAccount.getAccount.pipe(withServices, Effect.catchTag("DatabaseError", Effect.die)),
      )
      .handle("list", () =>
        Effect.gen(function* () {
          yield* RequireOwner.requireOwner;
          const repo = yield* UsersRepo.UsersRepo;
          return yield* repo.list;
        }).pipe(withServices, Effect.catchTag("DatabaseError", Effect.die)),
      )
      .handle("remove", ({ params }) =>
        RemoveMember.removeMember(params.id).pipe(
          withServices,
          Effect.catchTag(["DatabaseError", "VectorsError", "BlobsError"], Effect.die),
        ),
      );
  }),
);

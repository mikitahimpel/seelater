import * as Security from "@seelater/contracts-api/security";
import * as Effect from "effect/Effect";
import * as UsersRepo from "./users-repo.ts";

export const forEachUser = <A, E, R>(
  name: string,
  job: Effect.Effect<A, E, R>,
): Effect.Effect<ReadonlyArray<A>, never, Exclude<R, Security.CurrentUser> | UsersRepo.UsersRepo> =>
  Effect.gen(function* () {
    const repo = yield* UsersRepo.UsersRepo;
    const users = yield* repo.listAll.pipe(Effect.orDie);
    const results: Array<A> = [];
    for (const user of users) {
      yield* job.pipe(
        Effect.provideService(Security.CurrentUser, user),
        Effect.matchCauseEffect({
          onSuccess: (result) => Effect.sync(() => void results.push(result)),
          onFailure: (cause) => Effect.logError(`${name}: failed for user ${user.id}`, cause),
        }),
      );
    }
    return results;
  });

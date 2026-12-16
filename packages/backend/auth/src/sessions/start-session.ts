import type * as User from "@seelater/contracts-domain/user";
import * as DateTime from "effect/DateTime";
import * as Duration from "effect/Duration";
import * as Effect from "effect/Effect";
import * as SessionToken from "./session-token.ts";
import * as SessionsRepo from "./sessions-repo.ts";

export const sessionTtl = Duration.days(30);

export interface Method {
  readonly method: "passkey" | "google";
}

export const startSession = Effect.fn("startSession")(function* (userId: User.UserId, how: Method) {
  const repo = yield* SessionsRepo.SessionsRepo;
  const token = yield* SessionToken.generate;
  const createdAt = yield* DateTime.now;
  const expiresAt = DateTime.addDuration(createdAt, sessionTtl);
  yield* repo.insert({
    id: yield* SessionToken.hash(token),
    userId,
    method: how.method,
    createdAt,
    expiresAt,
  });
  return { token, expiresAt };
});

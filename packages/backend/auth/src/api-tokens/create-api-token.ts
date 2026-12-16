import * as ApiToken from "@seelater/contracts-domain/api-token";
import type * as Device from "@seelater/contracts-domain/device";
import * as Errors from "@seelater/contracts-domain/errors";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as ApiTokenSecret from "./api-token-secret.ts";
import * as ApiTokensRepo from "./api-tokens-repo.ts";

export const createApiToken = Effect.fn("createApiToken")(function* (deviceId: Device.DeviceId) {
  const repo = yield* ApiTokensRepo.ApiTokensRepo;
  if (!(yield* repo.deviceExists(deviceId))) {
    return yield* new Errors.NotFound({ resource: "device", id: deviceId });
  }
  const token = yield* ApiTokenSecret.generate;
  const info = yield* repo.insert({
    id: ApiToken.ApiTokenId.make(crypto.randomUUID()),
    deviceId,
    hash: yield* ApiTokenSecret.hash(token),
    createdAt: yield* DateTime.now,
  });
  return { ...info, token } satisfies ApiToken.CreatedApiToken;
});

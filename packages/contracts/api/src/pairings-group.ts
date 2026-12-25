import * as ApiToken from "@seelater/contracts-domain/api-token";
import * as Device from "@seelater/contracts-domain/device";
import * as Pairing from "@seelater/contracts-domain/pairing";
import { Schema } from "effect";
import { HttpApiEndpoint, HttpApiGroup, HttpApiSchema } from "effect/http-api";
import * as ErrorStatuses from "./error-statuses.ts";
import * as Security from "./security.ts";

export const ApprovePairing = Schema.Struct({
  code: Pairing.PairingCode,
  name: Device.DeviceName,
  kind: Schema.optional(Device.ExtensionKind),
}).annotate({ identifier: "ApprovePairing" });
export type ApprovePairing = typeof ApprovePairing.Type;

export const ClaimPairing = Schema.Struct({
  code: Pairing.PairingCode,
}).annotate({ identifier: "ClaimPairing" });
export type ClaimPairing = typeof ClaimPairing.Type;

export class PairingsGroup extends HttpApiGroup.make("pairings")
  .add(
    HttpApiEndpoint.post("approve", "/pairings", {
      payload: ApprovePairing,
      success: Device.Device.pipe(HttpApiSchema.status(201)),
      error: ErrorStatuses.Conflict,
    }).middleware(Security.Authorization),
  )
  .add(
    HttpApiEndpoint.post("claim", "/pairings/claim", {
      payload: ClaimPairing,
      success: ApiToken.CreatedApiToken.pipe(HttpApiSchema.status(201)),
      error: ErrorStatuses.NotFound,
    }),
  ) {}

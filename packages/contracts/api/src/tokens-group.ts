import * as ApiToken from "@seelater/contracts-domain/api-token";
import * as Device from "@seelater/contracts-domain/device";
import { Schema } from "effect";
import { HttpApiEndpoint, HttpApiGroup, HttpApiSchema } from "effect/http-api";
import * as ErrorStatuses from "./error-statuses.ts";
import * as Security from "./security.ts";

export const CreateToken = Schema.Struct({
  deviceId: Device.DeviceId,
}).annotate({ identifier: "CreateToken" });
export type CreateToken = typeof CreateToken.Type;

export class TokensGroup extends HttpApiGroup.make("tokens")
  .add(
    HttpApiEndpoint.get("list", "/tokens", {
      success: Schema.Array(ApiToken.ApiTokenInfo),
    }),
    HttpApiEndpoint.post("create", "/tokens", {
      payload: CreateToken,
      success: ApiToken.CreatedApiToken.pipe(HttpApiSchema.status(201)),
      error: ErrorStatuses.NotFound,
    }),
    HttpApiEndpoint.delete("revoke", "/tokens/:id", {
      params: { id: ApiToken.ApiTokenId },
      success: HttpApiSchema.NoContent,
      error: ErrorStatuses.NotFound,
    }),
  )
  .middleware(Security.Authorization) {}

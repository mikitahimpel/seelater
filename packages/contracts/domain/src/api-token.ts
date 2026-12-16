import { Schema } from "effect";
import * as Device from "./device.ts";
import * as Timestamp from "./timestamp.ts";

export const ApiTokenId = Schema.String.pipe(
  Schema.check(Schema.isNonEmpty()),
  Schema.brand("ApiTokenId"),
).annotate({ identifier: "ApiTokenId" });
export type ApiTokenId = typeof ApiTokenId.Type;

export const mcpTokenName = "Claude (MCP)";

export const ApiTokenInfo = Schema.Struct({
  id: ApiTokenId,
  deviceId: Schema.NullOr(Device.DeviceId),
  name: Schema.NullOr(Schema.String.pipe(Schema.check(Schema.isNonEmpty()))),
  createdAt: Timestamp.Timestamp,
  revokedAt: Schema.NullOr(Timestamp.Timestamp),
  lastUsedAt: Schema.optionalKey(Schema.NullOr(Timestamp.Timestamp)),
}).annotate({ identifier: "ApiTokenInfo" });
export type ApiTokenInfo = typeof ApiTokenInfo.Type;

export const CreatedApiToken = Schema.Struct({
  ...ApiTokenInfo.fields,
  token: Schema.RedactedFromValue(Schema.String.pipe(Schema.check(Schema.isNonEmpty()))),
}).annotate({ identifier: "CreatedApiToken" });
export type CreatedApiToken = typeof CreatedApiToken.Type;

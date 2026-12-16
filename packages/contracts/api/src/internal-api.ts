import * as ApiToken from "@seelater/contracts-domain/api-token";
import * as User from "@seelater/contracts-domain/user";
import { Schema } from "effect";
import { HttpApi, HttpApiEndpoint, HttpApiGroup, HttpApiSchema, OpenApi } from "effect/http-api";
import * as ErrorStatuses from "./error-statuses.ts";

export const CreateMcpTokenForSession = Schema.Struct({
  session: Schema.String.pipe(Schema.check(Schema.isNonEmpty(), Schema.isMaxLength(512))),
}).annotate({ identifier: "CreateMcpTokenForSession" });
export type CreateMcpTokenForSession = typeof CreateMcpTokenForSession.Type;

export const McpTokenForSession = Schema.Struct({
  ...ApiToken.CreatedApiToken.fields,
  userId: User.UserId,
}).annotate({ identifier: "McpTokenForSession" });
export type McpTokenForSession = typeof McpTokenForSession.Type;

export class InternalGroup extends HttpApiGroup.make("internal").add(
  HttpApiEndpoint.post("createMcpTokenForSession", "/internal/mcp-tokens/session", {
    payload: CreateMcpTokenForSession,
    success: McpTokenForSession.pipe(HttpApiSchema.status(201)),
    error: ErrorStatuses.Unauthorized,
  }),
) {}

export class InternalApi extends HttpApi.make("seelater-internal")
  .add(InternalGroup)
  .annotateMerge(OpenApi.annotations({ title: "SeeLater internal API" })) {}

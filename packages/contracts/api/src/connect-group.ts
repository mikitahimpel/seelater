import { Schema } from "effect";
import { HttpApiEndpoint, HttpApiGroup } from "effect/http-api";
import * as Security from "./security.ts";

export const ConnectInfo = Schema.Struct({
  mcpUrl: Schema.NullOr(Schema.String.pipe(Schema.check(Schema.isNonEmpty()))),
}).annotate({ identifier: "ConnectInfo" });
export type ConnectInfo = typeof ConnectInfo.Type;

export class ConnectGroup extends HttpApiGroup.make("connect")
  .add(
    HttpApiEndpoint.get("info", "/connect/info", {
      success: ConnectInfo,
    }),
  )
  .middleware(Security.Authorization) {}

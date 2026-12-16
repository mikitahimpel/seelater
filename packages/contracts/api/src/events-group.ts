import { HttpApiEndpoint, HttpApiGroup } from "effect/http-api";
import * as ErrorStatuses from "./error-statuses.ts";
import * as Security from "./security.ts";

export const path = "/events";

export class EventsGroup extends HttpApiGroup.make("events")
  .add(HttpApiEndpoint.get("stream", path, { error: ErrorStatuses.UpgradeRequired }))
  .middleware(Security.Authorization) {}

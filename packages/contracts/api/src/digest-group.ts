import * as Digest from "@seelater/contracts-domain/digest";
import { HttpApiEndpoint, HttpApiGroup } from "effect/http-api";
import * as ErrorStatuses from "./error-statuses.ts";
import * as Security from "./security.ts";

export class DigestGroup extends HttpApiGroup.make("digest")
  .add(
    HttpApiEndpoint.get("latest", "/digest/latest", {
      success: Digest.Digest,
      error: ErrorStatuses.NotFound,
    }),
  )
  .middleware(Security.Authorization) {}

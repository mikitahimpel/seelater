import * as Api from "@stash/contracts-api/api";
import * as Errors from "@stash/contracts-domain/errors";
import * as Effect from "effect/Effect";
import * as HttpApiBuilder from "effect/http-api/HttpApiBuilder";

export const layer = HttpApiBuilder.group(Api.StashApi, "events", (handlers) =>
  handlers.handle("stream", () =>
    Effect.fail(new Errors.UpgradeRequired({ message: "GET /events is a WebSocket" })),
  ),
);

import * as Api from "@seelater/contracts-api/api";
import * as Errors from "@seelater/contracts-domain/errors";
import * as Effect from "effect/Effect";
import * as HttpApiBuilder from "effect/http-api/HttpApiBuilder";

export const layer = HttpApiBuilder.group(Api.SeeLaterApi, "events", (handlers) =>
  handlers.handle("stream", () =>
    Effect.fail(new Errors.UpgradeRequired({ message: "GET /events is a WebSocket" })),
  ),
);

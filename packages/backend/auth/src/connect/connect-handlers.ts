import * as SeeLaterConfig from "@seelater/backend-platform/seelater-config";
import * as Api from "@seelater/contracts-api/api";
import * as Effect from "effect/Effect";
import * as HttpApiBuilder from "effect/http-api/HttpApiBuilder";

export const mcpUrl = (mcpOrigin: string | undefined): string | null =>
  mcpOrigin === undefined ? null : `${mcpOrigin}/mcp`;

export const layer = HttpApiBuilder.group(Api.SeeLaterApi, "connect", (handlers) =>
  Effect.gen(function* () {
    const config = yield* SeeLaterConfig.SeeLaterConfig;
    return handlers.handle("info", () => Effect.succeed({ mcpUrl: mcpUrl(config.mcpOrigin) }));
  }),
);

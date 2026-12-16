import * as Api from "@seelater/contracts-api/api";
import * as Effect from "effect/Effect";
import * as HttpApiBuilder from "effect/http-api/HttpApiBuilder";
import * as SearchService from "./search-service.ts";

export const layer = HttpApiBuilder.group(Api.SeeLaterApi, "search", (handlers) =>
  Effect.gen(function* () {
    const service = yield* SearchService.SearchService;
    return handlers.handle("search", ({ query: { q, mode, ...filters } }) =>
      service.search(mode === undefined ? { q, filters } : { q, mode, filters }).pipe(Effect.orDie),
    );
  }),
);

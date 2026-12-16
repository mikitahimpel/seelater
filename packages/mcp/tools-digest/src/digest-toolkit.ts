import { Effect } from "effect";
import { Toolkit } from "effect/ai";
import * as GetLatestDigest from "./get-latest-digest-tool.ts";

export const toolkit = Toolkit.make(GetLatestDigest.tool);

export const layer = toolkit.toLayer(
  Effect.gen(function* () {
    return toolkit.of({ get_latest_digest: yield* GetLatestDigest.handler });
  }),
);

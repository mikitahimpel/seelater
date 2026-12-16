import * as LinksRepo from "@seelater/backend-links/links-repo";
import * as SaveRateLimiter from "@seelater/backend-links/save-rate-limiter";
import * as Testing from "@seelater/backend-platform/testing";
import * as AiQuota from "@seelater/backend-users/ai-quota";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Schedule from "effect/Schedule";
import * as ContentHttp from "../src/content-http.ts";
import * as EnrichPolicy from "../src/enrich-policy.ts";
import * as EnrichmentRepo from "../src/enrichment-repo.ts";
import * as FakeHttp from "./fake-http.ts";
import * as FakeLanguageModel from "./fake-language-model.ts";

export const layer = (
  routes: Readonly<Record<string, FakeHttp.Route>>,
  ...replies: ReadonlyArray<FakeLanguageModel.Reply>
) =>
  Layer.mergeAll(
    EnrichmentRepo.layer,
    LinksRepo.layer,
    SaveRateLimiter.layer(SaveRateLimiter.defaultOptions),
    AiQuota.layer,
  ).pipe(
    Layer.provideMerge(
      Layer.mergeAll(
        Testing.layerDatabase,
        Testing.layerCurrentUser(),
        Testing.layerEnrichmentQueue,
        Testing.layerLinkEvents,
        Testing.layerKv,
        Testing.layerBlobs,
        Testing.layerVectors,
        Testing.layerAi(),
        FakeHttp.layer(routes),
        FakeLanguageModel.layer(...replies),
      ),
    ),
  );

export const noDelays = <A, E, R>(self: Effect.Effect<A, E, R>) =>
  self.pipe(
    Effect.provideService(EnrichPolicy.EnrichPolicy, {
      ...EnrichPolicy.defaultPolicy,
      retrySchedule: Schedule.forever,
    }),
    Effect.provideService(ContentHttp.FetchPolicy, {
      ...ContentHttp.defaultPolicy,
      retrySchedule: Schedule.forever,
    }),
  );

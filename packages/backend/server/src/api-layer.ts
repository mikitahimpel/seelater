import * as ApiTokensRepo from "@seelater/backend-auth/api-tokens-repo";
import * as AuthorizationLive from "@seelater/backend-auth/authorization-live";
import * as GoogleClient from "@seelater/backend-auth/google-client";
import * as AppHandoffsStore from "@seelater/backend-auth/app-handoffs-store";
import * as GoogleFlowsStore from "@seelater/backend-auth/google-flows-store";
import * as PasskeyChallenges from "@seelater/backend-auth/passkey-challenges";
import * as PasskeysRepo from "@seelater/backend-auth/passkeys-repo";
import * as SignInRateLimiter from "@seelater/backend-auth/sign-in-rate-limiter";
import * as InternalHandlers from "@seelater/backend-auth/internal-handlers";
import * as SessionVerifierLive from "@seelater/backend-auth/session-verifier-live";
import * as PairingsRepo from "@seelater/backend-auth/pairings-repo";
import * as SessionsRepo from "@seelater/backend-auth/sessions-repo";
import * as DigestsRepo from "@seelater/backend-digest/digests-repo";
import type * as Ai from "@seelater/backend-platform/ai";
import type * as Blobs from "@seelater/backend-platform/blobs";
import * as LinksRepo from "@seelater/backend-links/links-repo";
import * as SaveRateLimiter from "@seelater/backend-links/save-rate-limiter";
import type * as D1Database from "@seelater/backend-platform/d1-database";
import type * as EnrichmentQueue from "@seelater/backend-platform/enrichment-queue";
import type * as GoogleConfig from "@seelater/backend-platform/google-config";
import type * as Kv from "@seelater/backend-platform/kv";
import type * as LinkEvents from "@seelater/backend-platform/link-events";
import * as SeeLaterConfig from "@seelater/backend-platform/seelater-config";
import type * as Vectors from "@seelater/backend-platform/vectors";
import * as SearchRepo from "@seelater/backend-search/search-repo";
import * as SearchService from "@seelater/backend-search/search-service";
import * as AiQuota from "@seelater/backend-users/ai-quota";
import * as InvitesRepo from "@seelater/backend-users/invites-repo";
import * as UsersRepo from "@seelater/backend-users/users-repo";
import * as CommandsRepo from "@seelater/backend-tabs/commands-repo";
import * as DevicesRepo from "@seelater/backend-tabs/devices-repo";
import * as OpenTabsRepo from "@seelater/backend-tabs/open-tabs-repo";
import * as Api from "@seelater/contracts-api/api";
import * as InternalApi from "@seelater/contracts-api/internal-api";
import * as Effect from "effect/Effect";
import type * as HttpClient from "effect/http/HttpClient";
import * as HttpRouter from "effect/http/HttpRouter";
import * as HttpServer from "effect/http/HttpServer";
import * as HttpServerResponse from "effect/http/HttpServerResponse";
import * as HttpApiBuilder from "effect/http-api/HttpApiBuilder";
import * as Layer from "effect/Layer";
import * as Handlers from "./handlers.ts";

export type Requirements =
  | D1Database.Database
  | EnrichmentQueue.EnrichmentQueue
  | Kv.Kv
  | SeeLaterConfig.SeeLaterConfig
  | GoogleConfig.GoogleConfig
  | HttpClient.HttpClient
  | Ai.Ai
  | Vectors.Vectors
  | Blobs.Blobs
  | LinkEvents.LinkEvents;

const health = HttpRouter.add("GET", "/health", HttpServerResponse.jsonUnsafe({ status: "ok" }));

const cors = Layer.unwrap(
  Effect.gen(function* () {
    const config = yield* SeeLaterConfig.SeeLaterConfig;
    return HttpRouter.cors({
      allowedOrigins: [config.webOrigin],
      allowedMethods: ["GET", "POST", "PATCH", "DELETE", "OPTIONS"],
      allowedHeaders: ["authorization", "content-type"],
      credentials: true,
      maxAge: 86_400,
    });
  }),
);

export const layer: Layer.Layer<never, never, HttpRouter.HttpRouter | Requirements> =
  Layer.mergeAll(
    HttpApiBuilder.layer(Api.SeeLaterApi).pipe(
      Layer.provide(Handlers.layer),
      Layer.provide(AuthorizationLive.layer),
      Layer.provide(SessionVerifierLive.layer),
      Layer.provide(GoogleClient.layer),
      Layer.provide(
        Layer.mergeAll(
          ApiTokensRepo.layer,
          PairingsRepo.layer,
          SessionsRepo.layer,
          PasskeysRepo.layer,
          PasskeyChallenges.layer,
          GoogleFlowsStore.layer,
          AppHandoffsStore.layer,
          SignInRateLimiter.layer(),
        ),
      ),
      Layer.provide(SearchService.layer),
      Layer.provide(SearchRepo.layer),
      Layer.provide(Layer.mergeAll(DevicesRepo.layer, OpenTabsRepo.layer, CommandsRepo.layer)),
      Layer.provide(DigestsRepo.layer),
      Layer.provide(LinksRepo.layer),
      Layer.provide(SaveRateLimiter.layer()),
      Layer.provide(Layer.mergeAll(UsersRepo.layer, InvitesRepo.layer, AiQuota.layer)),
    ),
    health,
    cors,
  ).pipe(Layer.provide(HttpServer.layerServices));

export const internalLayer: Layer.Layer<never, never, HttpRouter.HttpRouter | Requirements> =
  Layer.mergeAll(
    layer,
    HttpApiBuilder.layer(InternalApi.InternalApi).pipe(
      Layer.provide(InternalHandlers.layer),
      Layer.provide(SessionVerifierLive.layer),
      Layer.provide(Layer.mergeAll(ApiTokensRepo.layer, SessionsRepo.layer)),
      Layer.provide(HttpServer.layerServices),
    ),
  );

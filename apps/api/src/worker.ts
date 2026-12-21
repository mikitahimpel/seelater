import { handleLoginNotConfigured } from "@seelater/backend-auth/login-not-configured";
import * as DigestsRepo from "@seelater/backend-digest/digests-repo";
import * as LinksRepo from "@seelater/backend-links/links-repo";
import * as ClassifyLink from "@seelater/backend-enrichment/classify-link";
import * as EnrichmentRepo from "@seelater/backend-enrichment/enrichment-repo";
import * as Ai from "@seelater/backend-platform/ai";
import * as AnthropicConfig from "@seelater/backend-platform/anthropic-config";
import * as Blobs from "@seelater/backend-platform/blobs";
import * as D1Database from "@seelater/backend-platform/d1-database";
import * as EnrichmentQueue from "@seelater/backend-platform/enrichment-queue";
import * as GoogleConfig from "@seelater/backend-platform/google-config";
import * as HttpClientLive from "@seelater/backend-platform/http-client";
import * as Kv from "@seelater/backend-platform/kv";
import * as LinkEventsService from "@seelater/backend-platform/link-events";
import * as LinkEventsObject from "@seelater/backend-platform/link-events-object";
import * as SeeLaterConfig from "@seelater/backend-platform/seelater-config";
import * as Vectors from "@seelater/backend-platform/vectors";
import * as AiQuota from "@seelater/backend-users/ai-quota";
import * as UsersRepo from "@seelater/backend-users/users-repo";
import * as CommandsRepo from "@seelater/backend-tabs/commands-repo";
import * as DevicesRepo from "@seelater/backend-tabs/devices-repo";
import * as OpenTabsRepo from "@seelater/backend-tabs/open-tabs-repo";
import { DurableObject, env, WorkerEntrypoint } from "cloudflare:workers";
import * as Effect from "effect/Effect";
import * as HttpRouter from "effect/http/HttpRouter";
import * as Layer from "effect/Layer";
import * as Scheduler from "effect/Scheduler";
import * as ApiLayer from "@seelater/backend-server/api-layer";
import { handleEvents } from "@seelater/backend-server/events-upgrade";
import * as QueueHandler from "@seelater/backend-server/queue-handler";
import * as ScheduledHandler from "@seelater/backend-server/scheduled-handler";
import { handleSmoke } from "./smoke-routes.ts";
import type { WorkerEnv } from "./worker-env.ts";

const workerEnv = env as unknown as WorkerEnv;

const missingBinding = (name: string) => () =>
  Promise.reject(new Error(`binding ${name} is not configured`));

const platform = Layer.mergeAll(
  D1Database.layer(workerEnv.DB),
  EnrichmentQueue.layer(workerEnv.ENRICHMENT_QUEUE),
  Kv.layer(workerEnv.KV),
  SeeLaterConfig.layerFromEnv(workerEnv),
  GoogleConfig.layerFromEnv(workerEnv),
  HttpClientLive.layer,
  Ai.layer(workerEnv.AI ?? { run: missingBinding("AI") }),
  workerEnv.LINK_EVENTS === undefined
    ? LinkEventsService.layerNoop
    : LinkEventsService.layer(workerEnv.LINK_EVENTS),
  Vectors.layer(
    workerEnv.VECTORS ?? {
      upsert: missingBinding("VECTORS"),
      query: missingBinding("VECTORS"),
      getByIds: missingBinding("VECTORS"),
      deleteByIds: missingBinding("VECTORS"),
    },
  ),
  Blobs.layer(
    workerEnv.BLOBS ?? {
      put: missingBinding("BLOBS"),
      get: missingBinding("BLOBS"),
      delete: missingBinding("BLOBS"),
    },
  ),
);

const enrichment = QueueHandler.layer.pipe(
  Layer.provide(
    Layer.mergeAll(
      EnrichmentRepo.layer,
      LinksRepo.layer,
      AiQuota.layer,
      workerEnv.ANTHROPIC_API_KEY === undefined
        ? ClassifyLink.layerMissingKey
        : ClassifyLink.layerAnthropic.pipe(
            Layer.provide(AnthropicConfig.layerFromEnv(workerEnv)),
            Layer.orDie,
          ),
    ),
  ),
  Layer.provide(platform),
);

const scheduledJobs = ScheduledHandler.layer.pipe(
  Layer.provide(
    Layer.mergeAll(
      OpenTabsRepo.layer,
      CommandsRepo.layer,
      DevicesRepo.layer,
      LinksRepo.layer,
      DigestsRepo.layer,
      EnrichmentRepo.layer,
      UsersRepo.layer,
      AiQuota.layer,
    ),
  ),
  Layer.provideMerge(platform),
);

const syncScheduler = Layer.succeed(Scheduler.Scheduler)(new Scheduler.MixedScheduler("sync"));
const app = HttpRouter.toWebHandler(
  ApiLayer.layer.pipe(Layer.provide(platform), Layer.provideMerge(syncScheduler)),
);
const internalApp = HttpRouter.toWebHandler(
  ApiLayer.internalLayer.pipe(Layer.provide(platform), Layer.provideMerge(syncScheduler)),
);

export class InternalApi extends WorkerEntrypoint<WorkerEnv> {
  override fetch(request: Request): Promise<Response> {
    return internalApp.handler(request);
  }
}

export class LinkEvents extends DurableObject<WorkerEnv> {
  readonly #object: LinkEventsObject.LinkEventsObject;

  constructor(ctx: DurableObjectState, env: WorkerEnv) {
    super(ctx, env);
    this.#object = new LinkEventsObject.LinkEventsObject(ctx);
  }

  override fetch(request: Request): Promise<Response> {
    return this.#object.fetch(request);
  }

  override webSocketClose(socket: WebSocket): void {
    this.#object.webSocketClose(socket);
  }
}

export default {
  async fetch(request, env): Promise<Response> {
    return (
      (await handleSmoke(request, env)) ??
      handleLoginNotConfigured(request, env) ??
      (await handleEvents(request, app.handler, env.LINK_EVENTS, env.WEB_ORIGIN)) ??
      app.handler(request)
    );
  },

  async queue(batch): Promise<void> {
    await Effect.runPromise(
      QueueHandler.handleBatch(batch.messages).pipe(Effect.provide(enrichment)),
    );
  },

  async scheduled(controller): Promise<void> {
    await Effect.runPromise(
      ScheduledHandler.handleScheduled(controller.cron).pipe(Effect.provide(scheduledJobs)),
    );
  },
} satisfies ExportedHandler<WorkerEnv>;

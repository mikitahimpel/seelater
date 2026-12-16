import * as ServiceContext from "@seelater/backend-platform/service-context";
import * as AutoDoneTabs from "@seelater/backend-digest/auto-done-tabs";
import * as BuildWeeklyDigest from "@seelater/backend-digest/build-weekly-digest";
import type * as DigestsRepo from "@seelater/backend-digest/digests-repo";
import * as BackfillVectors from "@seelater/backend-enrichment/backfill-vectors";
import type * as EnrichmentRepo from "@seelater/backend-enrichment/enrichment-repo";
import * as RequeueBackfill from "@seelater/backend-enrichment/requeue-backfill";
import * as RequeuePending from "@seelater/backend-enrichment/requeue-pending";
import type * as LinksRepo from "@seelater/backend-links/links-repo";
import type * as EnrichmentQueue from "@seelater/backend-platform/enrichment-queue";
import type * as LinkEvents from "@seelater/backend-platform/link-events";
import type * as SeeLaterConfig from "@seelater/backend-platform/seelater-config";
import type * as Vectors from "@seelater/backend-platform/vectors";
import type * as CommandsRepo from "@seelater/backend-tabs/commands-repo";
import type * as DevicesRepo from "@seelater/backend-tabs/devices-repo";
import type * as OpenTabsRepo from "@seelater/backend-tabs/open-tabs-repo";
import type * as AiQuota from "@seelater/backend-users/ai-quota";
import * as ForEachUser from "@seelater/backend-users/for-each-user";
import type * as UsersRepo from "@seelater/backend-users/users-repo";
import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";

export const autoDoneCron = "0 3 * * *";
export const weeklyDigestCron = "0 6 * * 1";

export const requeuePendingCron = "0 * * * *";

export class ScheduledJobs extends Context.Service<
  ScheduledJobs,
  { readonly run: (cron: string) => Effect.Effect<void, unknown> }
>()("@seelater/backend-server/ScheduledJobs") {}

export const layerNoop: Layer.Layer<ScheduledJobs> = Layer.succeed(ScheduledJobs)({
  run: (cron) => Effect.log(`scheduled: ${cron} has no jobs`),
});

export type Requirements =
  | SeeLaterConfig.SeeLaterConfig
  | OpenTabsRepo.OpenTabsRepo
  | CommandsRepo.CommandsRepo
  | DevicesRepo.DevicesRepo
  | LinksRepo.LinksRepo
  | EnrichmentQueue.EnrichmentQueue
  | LinkEvents.LinkEvents
  | DigestsRepo.DigestsRepo
  | EnrichmentRepo.EnrichmentRepo
  | UsersRepo.UsersRepo
  | AiQuota.AiQuota
  | Vectors.Vectors;

const step = <A, E, R>(name: string, effect: Effect.Effect<A, E, R>) =>
  effect.pipe(Effect.catchCause((cause) => Effect.logError(`scheduled: ${name} failed`, cause)));

const jobs: Record<string, Effect.Effect<unknown, unknown, Requirements>> = {
  [autoDoneCron]: ForEachUser.forEachUser("auto-done", AutoDoneTabs.autoDoneTabs()),
  [weeklyDigestCron]: ForEachUser.forEachUser(
    "weekly digest",
    BuildWeeklyDigest.buildWeeklyDigest(),
  ),
  [requeuePendingCron]: ForEachUser.forEachUser(
    "requeue",
    step("requeue pending", RequeuePending.requeuePending()).pipe(
      Effect.andThen(step("requeue backfill", RequeueBackfill.requeueBackfill())),
      Effect.andThen(step("vector backfill", BackfillVectors.backfillVectors())),
    ),
  ),
};

export const layer: Layer.Layer<ScheduledJobs, never, Requirements> = Layer.effect(ScheduledJobs)(
  Effect.gen(function* () {
    const context = yield* ServiceContext.capture<Requirements>();
    return {
      run: (cron) => {
        const job = jobs[cron];
        return job === undefined
          ? Effect.logWarning(`scheduled: no job for cron ${cron}`)
          : Effect.log(`scheduled: ${cron}`).pipe(
              Effect.andThen(job),
              Effect.asVoid,
              Effect.provideContext(context),
            );
      },
    };
  }),
);

export const handleScheduled = (cron: string): Effect.Effect<void, unknown, ScheduledJobs> =>
  ScheduledJobs.use((jobs) => jobs.run(cron));

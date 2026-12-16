import * as ServiceContext from "@seelater/backend-platform/service-context";
import * as BackfillMetadata from "@seelater/backend-enrichment/backfill-metadata";
import * as EnrichLink from "@seelater/backend-enrichment/enrich-link";
import * as EnrichmentRepo from "@seelater/backend-enrichment/enrichment-repo";
import * as EnrichmentQueue from "@seelater/backend-platform/enrichment-queue";
import * as Security from "@seelater/contracts-api/security";
import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";

export class EnrichmentConsumer extends Context.Service<
  EnrichmentConsumer,
  {
    readonly consume: (message: EnrichmentQueue.EnrichmentMessage) => Effect.Effect<void, unknown>;
  }
>()("@seelater/backend-server/EnrichmentConsumer") {}

const received = (message: EnrichmentQueue.EnrichmentMessage) =>
  Effect.log(
    `enrichment: received ${message.linkId}${message.task === undefined ? "" : ` (${message.task})`}`,
  );

export const layerNoop: Layer.Layer<EnrichmentConsumer> = Layer.succeed(EnrichmentConsumer)({
  consume: received,
});

const run = (
  message: EnrichmentQueue.EnrichmentMessage,
): Effect.Effect<{ readonly _tag: string }, unknown, Requirements> =>
  Effect.gen(function* () {
    const repo = yield* EnrichmentRepo.EnrichmentRepo;
    const owner = yield* repo.ownerOf(message.linkId);
    if (Option.isNone(owner)) return { _tag: "Missing" };
    const task: Effect.Effect<{ readonly _tag: string }, unknown, EnrichLink.Requirements> =
      message.task === "metadata"
        ? BackfillMetadata.backfillMetadata(message.linkId)
        : EnrichLink.enrichLink(message.linkId);
    return yield* Effect.provideService(task, Security.CurrentUser, owner.value);
  });

export type Requirements = Exclude<EnrichLink.Requirements, Security.CurrentUser>;

export const layer: Layer.Layer<EnrichmentConsumer, never, Requirements> = Layer.effect(
  EnrichmentConsumer,
)(
  Effect.gen(function* () {
    const context = yield* ServiceContext.capture<Requirements>();
    return {
      consume: (message) =>
        received(message).pipe(
          Effect.andThen(run(message)),
          Effect.tap((outcome) =>
            Effect.log(`enrichment: ${message.linkId} ${outcome._tag.toLowerCase()}`),
          ),
          Effect.provideContext(context),
        ),
    };
  }),
);

export interface QueueMessage {
  readonly id: string;
  readonly body: unknown;
  ack(): void;
  retry(): void;
}

const decode = Schema.decodeUnknownEffect(EnrichmentQueue.EnrichmentMessage);

export const handleBatch = (
  messages: ReadonlyArray<QueueMessage>,
): Effect.Effect<void, never, EnrichmentConsumer> =>
  Effect.gen(function* () {
    const consumer = yield* EnrichmentConsumer;
    yield* Effect.forEach(
      messages,
      (message) =>
        decode(message.body).pipe(
          Effect.flatMap(consumer.consume),
          Effect.matchCauseEffect({
            onSuccess: () => Effect.sync(() => message.ack()),
            onFailure: (cause) =>
              Effect.logError(`enrichment: message ${message.id} failed`, cause).pipe(
                Effect.andThen(Effect.sync(() => message.retry())),
              ),
          }),
        ),
      { discard: true },
    );
  });

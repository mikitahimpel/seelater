import * as Link from "@seelater/contracts-domain/link";
import * as Context from "effect/Context";
import * as Data from "effect/Data";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Schema from "effect/Schema";

export const EnrichmentMessage = Schema.Struct({
  linkId: Link.LinkId,
  task: Schema.optionalKey(Schema.Literal("metadata")),
});
export type EnrichmentMessage = typeof EnrichmentMessage.Type;

export class EnrichmentQueueError extends Data.TaggedError("EnrichmentQueueError")<{
  readonly cause: unknown;
}> {}

export interface QueueBinding {
  send(message: typeof EnrichmentMessage.Encoded): Promise<unknown>;
  sendBatch(messages: Iterable<{ body: typeof EnrichmentMessage.Encoded }>): Promise<unknown>;
}

export class EnrichmentQueue extends Context.Service<
  EnrichmentQueue,
  {
    readonly send: (message: EnrichmentMessage) => Effect.Effect<void, EnrichmentQueueError>;
    readonly sendBatch: (
      messages: ReadonlyArray<EnrichmentMessage>,
    ) => Effect.Effect<void, EnrichmentQueueError>;
  }
>()("@seelater/backend-platform/EnrichmentQueue") {}

const encode = Schema.encodeSync(EnrichmentMessage);

export const make = (queue: QueueBinding): EnrichmentQueue["Service"] => {
  const call = (f: () => Promise<unknown>) =>
    Effect.tryPromise({ try: f, catch: (cause) => new EnrichmentQueueError({ cause }) }).pipe(
      Effect.asVoid,
    );
  return {
    send: (message) => call(() => queue.send(encode(message))),
    sendBatch: (messages) =>
      messages.length === 0
        ? Effect.void
        : call(() => queue.sendBatch(messages.map((message) => ({ body: encode(message) })))),
  };
};

export const layer = (queue: QueueBinding): Layer.Layer<EnrichmentQueue> =>
  Layer.succeed(EnrichmentQueue)(make(queue));

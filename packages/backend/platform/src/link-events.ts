import * as LinkEvent from "@seelater/contracts-domain/link-event";
import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Schema from "effect/Schema";

export type Published =
  | LinkEvent.LinkUpdated
  | LinkEvent.LinkDeleted
  | LinkEvent.TabsUpdated
  | LinkEvent.DeviceUpdated;

export class LinkEvents extends Context.Service<
  LinkEvents,
  {
    readonly publish: (userId: string, event: Published) => Effect.Effect<void>;
    readonly publishAll: (userId: string, events: ReadonlyArray<Published>) => Effect.Effect<void>;
    readonly close: (userId: string) => Effect.Effect<void>;
  }
>()("@seelater/backend-platform/LinkEvents") {}

export const publishPath = "/publish";

export const closePath = "/close";

export const publishTimeoutMillis = 2000;

export interface Stub {
  fetch(input: string, init: { method: string; body?: string }): Promise<{ status: number }>;
}

export interface Namespace<S = Stub> {
  idFromName(name: string): unknown;
  get(id: never): S;
}

export const stub = <S>(namespace: Namespace<S>, userId: string): S =>
  namespace.get(namespace.idFromName(objectName(userId)) as never);

export const objectName = (userId: string): string => `user:${userId}`;

const encode = Schema.encodeSync(LinkEvent.LinkEventFromJson);

export const make = (namespace: Namespace): LinkEvents["Service"] => {
  const publishAll = (userId: string, events: ReadonlyArray<Published>): Effect.Effect<void> =>
    events.length === 0
      ? Effect.void
      : Effect.tryPromise(() =>
          stub(namespace, userId).fetch(`https://link-events${publishPath}`, {
            method: "POST",
            body: events.map((event) => encode(event)).join("\n"),
          }),
        ).pipe(
          Effect.timeout(publishTimeoutMillis),
          Effect.asVoid,
          Effect.catchCause((cause) =>
            Effect.logWarning(
              `link events: ${events.map((event) => event.type).join(", ")} not published`,
              cause,
            ),
          ),
        );
  return {
    publish: (userId, event) => publishAll(userId, [event]),
    publishAll,
    close: (userId) =>
      Effect.tryPromise(() =>
        stub(namespace, userId).fetch(`https://link-events${closePath}`, { method: "POST" }),
      ).pipe(
        Effect.timeout(publishTimeoutMillis),
        Effect.asVoid,
        Effect.catchCause((cause) => Effect.logWarning("link events: streams not closed", cause)),
      ),
  };
};

export const layer = (namespace: Namespace): Layer.Layer<LinkEvents> =>
  Layer.succeed(LinkEvents)(make(namespace));

export const layerNoop: Layer.Layer<LinkEvents> = Layer.succeed(LinkEvents)({
  publish: () => Effect.void,
  publishAll: () => Effect.void,
  close: () => Effect.void,
});

import * as Events from "@seelater/contracts-api/events";
import * as LinksGroup from "@seelater/contracts-api/links";
import type * as Link from "@seelater/contracts-domain/link";
import * as LinkEvent from "@seelater/contracts-domain/link-event";
import * as WebPlatform from "@seelater/web-platform/live";
import * as LiveSocket from "@seelater/web-platform/live-socket";
import * as Visibility from "@seelater/web-platform/visibility";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Atom from "effect/reactivity/Atom";
import type * as AtomRegistry from "effect/reactivity/AtomRegistry";
import * as Schema from "effect/Schema";
import * as Stream from "effect/Stream";
import * as SubscriptionRef from "effect/SubscriptionRef";
import * as ApiBaseUrl from "./api-base-url.ts";
import * as LinkPatches from "./link-patches.ts";
import * as TabPatches from "./tab-patches.ts";
import { SeeLaterApiClient } from "./seelater-api-client.ts";

export const keepAlive: LiveSocket.KeepAlive = {
  ping: LinkEvent.ping,
  pong: LinkEvent.pong,
  everyMillis: 25_000,
  timeoutMillis: 10_000,
};

export interface Backoff {
  readonly firstMillis: number;
  readonly maxMillis: number;
}

export interface Timings {
  readonly reconnect: Backoff;
  readonly poll: Backoff;
}

export const defaultTimings: Timings = {
  reconnect: { firstMillis: 1000, maxMillis: 30_000 },
  poll: { firstMillis: 3000, maxMillis: 30_000 },
};

export const timings: Atom.Writable<Timings> = Atom.make(defaultTimings).pipe(Atom.keepAlive);

export const catchUpMaxPages = 5;

export const catchUpOverlapMillis = 5000;

export const url = `${ApiBaseUrl.fromEnv.replace(/\/$/, "")}${Events.path}`;

export const layer: Atom.Writable<Layer.Layer<LiveSocket.LiveSocket | Visibility.Visibility>> =
  Atom.make<Layer.Layer<LiveSocket.LiveSocket | Visibility.Visibility>>(
    Layer.mergeAll(WebPlatform.layerLiveSocket, WebPlatform.layerVisibility),
  ).pipe(Atom.keepAlive);

const runtime = Atom.runtime((get) =>
  Layer.merge(get(SeeLaterApiClient.runtime.layer), get(layer)),
);

const decode = Schema.decodeUnknownOption(LinkEvent.LinkEventFromJson);

const next = (millis: number, { maxMillis }: Backoff) => Math.min(millis * 2, maxMillis);

const run = (registry: AtomRegistry.AtomRegistry) =>
  Effect.gen(function* () {
    const client = yield* SeeLaterApiClient;
    const socket = yield* LiveSocket.LiveSocket;
    const visibility = yield* Visibility.Visibility;
    const { reconnect, poll } = registry.get(timings);

    let connected = false;
    const open = yield* SubscriptionRef.make(false);
    const setConnected = (value: boolean) =>
      Effect.suspend(() => {
        connected = value;
        return SubscriptionRef.set(open, value);
      });
    let since: DateTime.Utc | undefined;
    let reconnectIn: number = reconnect.firstMillis;

    const patch = (links: ReadonlyArray<Link.Link>) =>
      Effect.sync(() => {
        for (const link of links) LinkPatches.update(registry, link);
      });

    const catchUp = (from: DateTime.Utc) =>
      Effect.gen(function* () {
        let cursor: string | undefined;
        for (let page = 0; page < catchUpMaxPages; page++) {
          const result = yield* client.links.list({
            query: {
              updatedSince: DateTime.subtract(from, { milliseconds: catchUpOverlapMillis }),
              limit: LinksGroup.maxPageSize,
              ...(cursor === undefined ? {} : { cursor }),
            },
          });
          yield* patch(result.items);
          if (result.nextCursor === null) return;
          cursor = result.nextCursor;
        }
      }).pipe(Effect.ignore);

    const askPending = (ids: ReadonlySet<Link.LinkId>) =>
      ids.size === 0
        ? Effect.void
        : client.links
            .list({
              query: {
                ids: [...ids].slice(0, LinksGroup.maxPageSize),
                limit: LinksGroup.maxPageSize,
              },
            })
            .pipe(
              Effect.flatMap((page) => patch(page.items)),
              Effect.ignore,
            );

    const onMessage = (text: string) =>
      Effect.gen(function* () {
        const event = Option.getOrUndefined(decode(text));
        if (event === undefined) return;
        const previous = since;
        since = event.at;
        if (event.type === "tabs.updated") return TabPatches.record(registry, event);
        if (event.type === "device.updated") return TabPatches.recordDevice(registry, event);
        if (event.type !== "stream.ready") return LinkPatches.record(registry, event);
        yield* setConnected(true);
        reconnectIn = reconnect.firstMillis;
        if (previous !== undefined) {
          TabPatches.markGap(registry);
          yield* catchUp(previous);
        } else yield* askPending(LinkPatches.pending(registry));
      });

    const connection = Effect.gen(function* () {
      while (true) {
        yield* socket
          .messages(url, { keepAlive })
          .pipe(Stream.runForEach(onMessage), Effect.ignore);
        yield* setConnected(false);
        yield* Effect.sleep(reconnectIn);
        reconnectIn = next(reconnectIn, reconnect);
      }
    }).pipe(Effect.ensuring(setConnected(false)));

    const polling = Effect.gen(function* () {
      let wait: number = poll.firstMillis;
      let asked: ReadonlySet<Link.LinkId> = new Set();
      while (true) {
        if (connected) {
          yield* SubscriptionRef.changes(open).pipe(
            Stream.filter((isOpen) => !isOpen),
            Stream.take(1),
            Stream.runDrain,
          );
          wait = poll.firstMillis;
          asked = new Set();
        }
        yield* Effect.sleep(wait);
        const ids = connected ? new Set<Link.LinkId>() : LinkPatches.pending(registry);
        const fresh = [...ids].some((id) => !asked.has(id));
        if (ids.size === 0 || fresh) wait = poll.firstMillis;
        else wait = next(wait, poll);
        asked = ids;
        yield* askPending(ids);
      }
    });

    const focus = visibility.focused.pipe(
      Stream.runForEach(() =>
        connected && since !== undefined
          ? Effect.andThen(
              Effect.sync(() => TabPatches.markGap(registry)),
              catchUp(since),
            )
          : Effect.void,
      ),
    );

    const session = Effect.all([connection, polling, focus], {
      concurrency: "unbounded",
      discard: true,
    });

    yield* visibility.changes.pipe(
      Stream.switchMap((state) =>
        state === "visible" ? Stream.fromEffect(session) : Stream.empty,
      ),
      Stream.runDrain,
    );
  });

export const connection: Atom.Atom<unknown> = runtime.atom((get) => run(get.registry));

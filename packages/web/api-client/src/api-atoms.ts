import type * as SeeLaterApi from "@seelater/contracts-api/api";
import type * as Link from "@seelater/contracts-domain/link";
import * as Cause from "effect/Cause";
import * as Duration from "effect/Duration";
import * as Effect from "effect/Effect";
import type * as HttpApiClient from "effect/http-api/HttpApiClient";
import * as HttpClientError from "effect/http/HttpClientError";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import * as Atom from "effect/reactivity/Atom";
import type * as AtomRegistry from "effect/reactivity/AtomRegistry";
import * as Reactivity from "effect/reactivity/Reactivity";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";
import * as Stream from "effect/Stream";
import * as LinkPatches from "./link-patches.ts";
import { SeeLaterApiClient } from "./seelater-api-client.ts";

export type Client = HttpApiClient.ForApi<typeof SeeLaterApi.SeeLaterApi>;

export type Group = keyof Client;

export type Keys = ReadonlyArray<Group> | Reactivity.KeysInput;

type Defect = HttpClientError.HttpClientError | Schema.SchemaError;

const dieOnDefect = <A, E, R>(
  effect: Effect.Effect<A, E, R>,
): Effect.Effect<A, Exclude<E, Defect>, R> =>
  Effect.catch(effect, (error) =>
    HttpClientError.isHttpClientError(error) || Schema.isSchemaError(error)
      ? Effect.die(error)
      : Effect.fail(error as Exclude<E, Defect>),
  );

export const idleTTL: Duration.Duration = Duration.minutes(10);

const askedAt = new WeakMap<AtomRegistry.AtomRegistry, WeakMap<Atom.Atom<any>, number>>();
const lastAsked = (registry: AtomRegistry.AtomRegistry, atom: Atom.Atom<any>): number | undefined =>
  askedAt.get(registry)?.get(atom);
const markAsked = (registry: AtomRegistry.AtomRegistry, atom: Atom.Atom<any>): void => {
  let times = askedAt.get(registry);
  if (times === undefined) askedAt.set(registry, (times = new WeakMap()));
  times.set(atom, Date.now());
};

const revalidated = <A extends Atom.Atom<AsyncResult.AsyncResult<any, any>>>(
  atom: A,
  accepts?: (link: Link.Link) => boolean,
) => {
  const source = Atom.setIdleTTL(atom, idleTTL);
  const self: Atom.Atom<any> = Atom.transform(
    source,
    (get) => {
      const patched = (result: AsyncResult.AsyncResult<any, any>) => {
        const patches = get.once(LinkPatches.state);
        const laid = overlay(result, patches);
        const next =
          accepts === undefined ? laid : withNew(laid, patches, accepts, listAnsweredAt(result));
        LinkPatches.track(get.registry, self, AsyncResult.isSuccess(next) ? next.value : null);
        return next;
      };
      get.addFinalizer(() => LinkPatches.track(get.registry, self, undefined));
      const current = get.once(source);
      get.subscribe(source, (value) => get.setSelf(patched(value)));
      get.subscribe(LinkPatches.state, () => get.setSelf(patched(get.once(source))));
      if (AsyncResult.isInitial(current)) markAsked(get.registry, self);
      if (AsyncResult.isSuccess(current) && !current.waiting) {
        markAsked(get.registry, self);
        let active = true;
        get.addFinalizer(() => (active = false));
        get.registry.schedulerAsync.makeDispatcher().scheduleTask(() => {
          if (active) get.refresh(source);
        }, 0);
      }
      return patched(current);
    },
    { initialValueTarget: source },
  );
  return self as unknown as A;
};

const overlay = (
  result: AsyncResult.AsyncResult<any, any>,
  patches: LinkPatches.Patches,
): AsyncResult.AsyncResult<any, any> => {
  if (patches.size === 0 || AsyncResult.isInitial(result)) return result;
  if (AsyncResult.isSuccess(result)) {
    const value: unknown = LinkPatches.apply(result.value, patches);
    return value === result.value ? result : AsyncResult.map(result, () => value);
  }
  return AsyncResult.map(result, (value: unknown) => LinkPatches.apply(value, patches));
};

const answered = new WeakMap<object, number>();
const answeredAt = (key: object | undefined, seen: number): number => {
  if (key === undefined) return seen;
  const known = answered.get(key);
  if (known === undefined) answered.set(key, seen);
  return known ?? seen;
};
const listAnsweredAt = (source: AsyncResult.AsyncResult<any, any>): number => {
  if (AsyncResult.isSuccess(source)) {
    const { items } = source.value as { readonly items: ReadonlyArray<object> };
    return answeredAt(items[0], source.timestamp);
  }
  return AsyncResult.isFailure(source) ? answeredAt(source.cause, Date.now()) : Date.now();
};

const withNew = (
  result: AsyncResult.AsyncResult<any, any>,
  patches: LinkPatches.Patches,
  accepts: (link: Link.Link) => boolean,
  listedAt: number,
): AsyncResult.AsyncResult<any, any> => {
  if (patches.size === 0) return result;
  if (AsyncResult.isSuccess(result)) {
    const value = result.value as {
      readonly done: boolean;
      readonly items: ReadonlyArray<Link.Link>;
    };
    const items = LinkPatches.insert(value.items, {
      done: value.done,
      patches,
      accepts,
      answeredAt: listedAt,
    });
    return items === value.items ? result : AsyncResult.map(result, () => ({ ...value, items }));
  }
  if (!AsyncResult.isFailure(result) || !isEmpty(result.cause)) return result;
  const items = LinkPatches.insert([], { done: true, patches, accepts, answeredAt: listedAt });
  return items.length === 0
    ? result
    : AsyncResult.success({ done: true, items }, { waiting: result.waiting });
};

const isEmpty = (cause: Cause.Cause<unknown>): boolean =>
  cause.reasons.some(
    (reason) => reason._tag === "Fail" && reason.error instanceof Cause.NoSuchElementError,
  );

export const query = <A, E>(
  keys: Keys,
  run: (client: Client) => Effect.Effect<A, E>,
): Atom.Atom<AsyncResult.AsyncResult<A, Exclude<E, Defect>>> =>
  revalidated(
    SeeLaterApiClient.runtime.factory.withReactivity(keys)(
      SeeLaterApiClient.runtime.atom(dieOnDefect(SeeLaterApiClient.use(run))),
    ),
  );

export const mutation = <Arg, A, E>(
  invalidates: Keys,
  run: (client: Client, arg: Arg) => Effect.Effect<A, E>,
): Atom.AtomResultFn<Arg, A, Exclude<E, Defect>> =>
  SeeLaterApiClient.runtime.fn<Arg>()((arg) =>
    dieOnDefect(SeeLaterApiClient.use((client) => run(client, arg))).pipe(
      Reactivity.mutation(invalidates),
    ),
  );

export interface Page<A> {
  readonly items: ReadonlyArray<A>;
  readonly nextCursor: string | null;
}

export const pages = <A, E>(
  keys: Keys,
  run: (client: Client, cursor: string | undefined) => Effect.Effect<Page<A>, E>,
  options: { readonly accepts?: (link: Link.Link) => boolean } = {},
): Atom.Writable<Atom.PullResult<A, Exclude<E, Defect>>, void> =>
  revalidated(
    SeeLaterApiClient.runtime.factory.withReactivity(keys)(
      SeeLaterApiClient.runtime.pull(
        Stream.paginate(undefined as string | undefined, (cursor) =>
          dieOnDefect(SeeLaterApiClient.use((client) => run(client, cursor))).pipe(
            Effect.map((page) => [page.items, Option.fromNullishOr(page.nextCursor)] as const),
          ),
        ),
      ),
    ),
    options.accepts,
  );

export const prefetchHoldMillis = 5000;

export const prefetchFreshMillis = 1500;

interface Hold {
  readonly unmount: () => void;
  timer: ReturnType<typeof setTimeout>;
}
const holds = new WeakMap<AtomRegistry.AtomRegistry, Map<Atom.Atom<any>, Hold>>();

export const prefetch = (
  registry: AtomRegistry.AtomRegistry,
  queries: ReadonlyArray<Atom.Atom<AsyncResult.AsyncResult<any, any>>>,
): (() => void) => {
  let held = holds.get(registry);
  if (held === undefined) holds.set(registry, (held = new Map()));
  const mine = held;
  const release = (query: Atom.Atom<any>) => {
    const hold = mine.get(query);
    if (hold === undefined) return;
    mine.delete(query);
    clearTimeout(hold.timer);
    hold.unmount();
  };
  for (const query of queries) {
    const before = lastAsked(registry, query);
    const unmount = mine.has(query) ? undefined : registry.mount(query);
    const result = registry.get(query);
    const stale =
      before !== undefined &&
      lastAsked(registry, query) === before &&
      Date.now() - before >= prefetchFreshMillis;
    if (stale && AsyncResult.isSuccess(result) && !result.waiting) {
      markAsked(registry, query);
      registry.refresh(query);
    }
    const asked = unmount !== undefined || lastAsked(registry, query) !== before;
    const hold = mine.get(query);
    if (hold === undefined) {
      if (unmount !== undefined) {
        mine.set(query, { unmount, timer: setTimeout(() => release(query), prefetchHoldMillis) });
      }
    } else if (asked) {
      clearTimeout(hold.timer);
      hold.timer = setTimeout(() => release(query), prefetchHoldMillis);
    }
  }
  return () => {
    for (const query of queries) release(query);
  };
};

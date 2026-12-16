import type * as Link from "@seelater/contracts-domain/link";
import type * as LinkEvent from "@seelater/contracts-domain/link-event";
import * as DateTime from "effect/DateTime";
import * as Atom from "effect/reactivity/Atom";
import type * as AtomRegistry from "effect/reactivity/AtomRegistry";

export type Patch =
  | {
      readonly _tag: "Updated";
      readonly link: Link.Link;
      readonly at: number;
    }
  | { readonly _tag: "Deleted" };

export type Patches = ReadonlyMap<Link.LinkId, Patch>;

export const maxPatches = 500;

export const state: Atom.Writable<Patches> = Atom.make<Patches>(new Map()).pipe(Atom.keepAlive);

const millis = (link: Link.Link): number | undefined =>
  link.updatedAt === undefined ? undefined : DateTime.toEpochMillis(link.updatedAt);

export const isNewer = (incoming: Link.Link, held: Link.Link): boolean => {
  const a = millis(incoming);
  const b = millis(held);
  return a === undefined || b === undefined || a > b;
};

const isPlain = (value: unknown): value is Readonly<Record<string, unknown>> => {
  if (typeof value !== "object" || value === null) return false;
  const prototype = Object.getPrototypeOf(value) as unknown;
  return prototype === Object.prototype || prototype === null;
};

const isLink = (value: unknown): value is Link.Link =>
  isPlain(value) &&
  typeof value["id"] === "string" &&
  typeof value["url"] === "string" &&
  typeof value["status"] === "string" &&
  "enrichedAt" in value &&
  Array.isArray(value["tags"]);

const isDeleted = (value: unknown, patches: Patches): boolean =>
  isLink(value) && patches.get(value.id)?._tag === "Deleted";

const isDeletedItem = (item: unknown, patches: Patches): boolean =>
  isDeleted(item, patches) ||
  (isPlain(item) && !isLink(item) && Object.values(item).some((v) => isDeleted(v, patches)));

export const apply = <A>(value: A, patches: Patches): A => {
  if (patches.size === 0) return value;
  return walk(value, patches) as A;
};

const walk = (value: unknown, patches: Patches): unknown => {
  if (Array.isArray(value)) {
    let changed = false;
    const next: Array<unknown> = [];
    for (const item of value as ReadonlyArray<unknown>) {
      if (isDeletedItem(item, patches)) {
        changed = true;
        continue;
      }
      const walked = walk(item, patches);
      if (walked !== item) changed = true;
      next.push(walked);
    }
    return changed ? next : value;
  }
  if (isLink(value)) {
    const patch = patches.get(value.id);
    return patch?._tag === "Updated" && isNewer(patch.link, value)
      ? { ...value, ...patch.link }
      : value;
  }
  if (!isPlain(value)) return value;
  let next: Record<string, unknown> | undefined;
  for (const [key, item] of Object.entries(value)) {
    const walked = walk(item, patches);
    if (walked !== item) (next ??= { ...value })[key] = walked;
  }
  return next ?? value;
};

export const insertGraceMillis = 10_000;

const created = (link: Link.Link): number => DateTime.toEpochMillis(link.createdAt);

export const insert = <A extends Link.Link>(
  items: ReadonlyArray<A>,
  options: {
    readonly done: boolean;
    readonly patches: Patches;
    readonly accepts: (link: Link.Link) => boolean;
    readonly answeredAt: number;
  },
): ReadonlyArray<A> => {
  const { patches, accepts } = options;
  if (patches.size === 0) return items;
  const held = new Set<string>(items.map((item) => item.id));
  const last = items.at(-1);
  const oldest = options.done || last === undefined ? -Infinity : created(last);
  const fresh: Array<Link.Link> = [];
  for (const patch of patches.values()) {
    if (patch._tag !== "Updated" || held.has(patch.link.id)) continue;
    if (patch.at < options.answeredAt - insertGraceMillis) continue;
    if (created(patch.link) < oldest || !accepts(patch.link)) continue;
    fresh.push(patch.link);
  }
  if (fresh.length === 0) return items;
  fresh.sort((a, b) => created(b) - created(a));
  const next: Array<A> = [];
  let i = 0;
  for (const item of items) {
    while (i < fresh.length && created(fresh[i]!) > created(item)) next.push(fresh[i++] as A);
    next.push(item);
  }
  while (i < fresh.length) next.push(fresh[i++] as A);
  return next;
};

export const pendingMaxAgeMillis = 10 * 60_000;

const unenriched = (
  value: unknown,
  into: Map<Link.LinkId, number> = new Map(),
): Map<Link.LinkId, number> => {
  if (Array.isArray(value)) {
    for (const item of value as ReadonlyArray<unknown>) unenriched(item, into);
  } else if (isLink(value)) {
    if (value.enrichedAt === null) into.set(value.id, created(value));
  } else if (isPlain(value)) {
    for (const item of Object.values(value)) unenriched(item, into);
  }
  return into;
};

export const pendingIds = (value: unknown, now: number = Date.now()): Set<Link.LinkId> => {
  const ids = new Set<Link.LinkId>();
  for (const [id, savedAt] of unenriched(value)) {
    if (now - savedAt <= pendingMaxAgeMillis) ids.add(id);
  }
  return ids;
};

const put = (registry: AtomRegistry.AtomRegistry, id: Link.LinkId, patch: Patch): void =>
  registry.update(state, (patches) => {
    const next = new Map(patches);
    next.delete(id);
    next.set(id, patch);
    for (const oldest of next.keys()) {
      if (next.size <= maxPatches) break;
      next.delete(oldest);
    }
    return next;
  });

export const update = (registry: AtomRegistry.AtomRegistry, link: Link.Link): void => {
  const known = registry.get(state).get(link.id);
  if (known?._tag === "Deleted") return;
  if (known?._tag === "Updated" && !isNewer(link, known.link)) return;
  put(registry, link.id, { _tag: "Updated", link, at: Date.now() });
};

export const remove = (registry: AtomRegistry.AtomRegistry, id: Link.LinkId): void =>
  put(registry, id, { _tag: "Deleted" });

export const record = (registry: AtomRegistry.AtomRegistry, event: LinkEvent.LinkEvent): void => {
  if (event.type === "link.updated") update(registry, event.link);
  else if (event.type === "link.deleted") remove(registry, event.id);
};

const waiting = new WeakMap<
  AtomRegistry.AtomRegistry,
  Map<object, ReadonlyMap<Link.LinkId, number>>
>();

export const track = (registry: AtomRegistry.AtomRegistry, query: object, value: unknown): void => {
  let queries = waiting.get(registry);
  if (queries === undefined) waiting.set(registry, (queries = new Map()));
  if (value === undefined) queries.delete(query);
  else queries.set(query, unenriched(value));
};

export const pending = (
  registry: AtomRegistry.AtomRegistry,
  now: number = Date.now(),
): ReadonlySet<Link.LinkId> => {
  const ids = new Set<Link.LinkId>();
  for (const query of waiting.get(registry)?.values() ?? []) {
    for (const [id, savedAt] of query) if (now - savedAt <= pendingMaxAgeMillis) ids.add(id);
  }
  return ids;
};

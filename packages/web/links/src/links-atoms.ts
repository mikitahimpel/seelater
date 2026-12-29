import * as Clipboard from "@effect/platform-browser/Clipboard";
import type * as LinksGroup from "@seelater/contracts-api/links";
import type * as Device from "@seelater/contracts-domain/device";
import * as Link from "@seelater/contracts-domain/link";
import * as Space from "@seelater/contracts-domain/space";
import * as Tag from "@seelater/contracts-domain/tag";
import * as ApiAtoms from "@seelater/web-api-client/api-atoms";
import { SeeLaterApiClient } from "@seelater/web-api-client/seelater-api-client";
import type * as Catalogs from "@seelater/web-i18n/catalogs";
import type * as Translator from "@seelater/web-i18n/translator";
import * as WebPlatform from "@seelater/web-platform/live";
import * as Share from "@seelater/web-platform/share";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Atom from "effect/reactivity/Atom";
import * as Reactivity from "effect/reactivity/Reactivity";
import type * as AtomRegistry from "effect/reactivity/AtomRegistry";
import * as Schema from "effect/Schema";
import type { ToastMessage } from "@seelater/web-ui/toast-message";
import * as LinkDisplay from "./link-display.ts";
import * as LinkStatusActions from "./link-status-actions.ts";

export const Feed = Schema.Literals(["inbox", "new", "seen", "done"]);
export type Feed = typeof Feed.Type;

const legacyFeeds: Readonly<Record<string, Feed>> = {
  unseen: "new",
  recent: "inbox",
  all: "inbox",
};

export interface Filters {
  readonly feed: Feed;
  readonly tag: Tag.TagName | undefined;
  readonly type: Link.LinkType | undefined;
  readonly space: Space.SpaceName | undefined;
}

export const defaultFilters: Filters = {
  feed: "inbox",
  tag: undefined,
  type: undefined,
  space: undefined,
};

export type Query = Readonly<Record<string, string | null | ReadonlyArray<string | null>>>;

const first = (value: Query[string] | undefined): string | undefined => {
  const raw = typeof value === "string" || value == null ? value : value[0];
  return raw ?? undefined;
};

const decode =
  <A, I>(schema: Schema.Codec<A, I>) =>
  (value: string | undefined): A | undefined =>
    value === undefined
      ? undefined
      : Option.getOrUndefined(Schema.decodeUnknownOption(schema)(value));

export const fromQuery = (query: Query): Filters => ({
  feed:
    decode(Feed)(first(query.feed)) ?? legacyFeeds[first(query.feed) ?? ""] ?? defaultFilters.feed,
  tag: decode(Tag.TagName)(first(query.tag)),
  type: decode(Link.LinkType)(first(query.type)),
  space: decode(Space.SpaceName)(first(query.space)),
});

export const toQuery = (filters: Filters): Record<string, string> => ({
  ...(filters.feed === defaultFilters.feed ? {} : { feed: filters.feed }),
  ...(filters.tag === undefined ? {} : { tag: filters.tag }),
  ...(filters.type === undefined ? {} : { type: filters.type }),
  ...(filters.space === undefined ? {} : { space: filters.space }),
});

export const listQuery = (filters: Filters, cursor?: string): LinksGroup.ListLinksQuery => ({
  sort: "recent",
  ...(filters.feed === "inbox" ? { done: false } : { status: filters.feed }),
  ...(filters.tag === undefined ? {} : { tag: filters.tag }),
  ...(filters.type === undefined ? {} : { type: filters.type }),
  ...(filters.space === undefined ? {} : { space: filters.space }),
  ...(cursor === undefined ? {} : { cursor }),
});

export const shows = (filters: Filters, link: Link.Link): boolean =>
  filters.feed === "inbox" ? link.status !== "done" : link.status === filters.feed;

export const lists = (filters: Filters, link: Link.Link): boolean =>
  shows(filters, link) &&
  (filters.tag === undefined || link.tags.includes(filters.tag)) &&
  (filters.type === undefined || link.type === filters.type) &&
  (filters.space === undefined || inSpace(link, filters.space));

export const inSpace = (link: Link.Link, name: string): boolean =>
  link.space?.name.toLowerCase() === name.trim().toLowerCase();

const feedByKey = Atom.family((key: string) => {
  const filters = JSON.parse(key) as Filters;
  return ApiAtoms.pages(
    ["links"],
    (client, cursor) => client.links.list({ query: listQuery(filters, cursor) }),
    { accepts: (link) => lists(filters, link) },
  );
});

export const feed = (filters: Filters) =>
  feedByKey(
    JSON.stringify({
      feed: filters.feed,
      tag: filters.tag,
      type: filters.type,
      space: filters.space,
    }),
  );

export const spaces = ApiAtoms.query(["links"], (client) => client.links.spaces());

export const details = Atom.family((id: Link.LinkId) =>
  ApiAtoms.query(["links"], (client) => client.links.get({ params: { id } })),
);

export const setStatus = ApiAtoms.mutation(
  ["links"],
  (client, { id, status }: { readonly id: Link.LinkId; readonly status: Link.LinkStatus }) =>
    client.links.update({ params: { id }, payload: { status } }),
);

export const markOpened = SeeLaterApiClient.runtime.fn<Link.Link>()((link) => {
  const status = LinkStatusActions.opened(link);
  if (status === undefined) return Effect.succeed(link);
  return SeeLaterApiClient.use((client) =>
    client.links.update({ params: { id: link.id }, payload: { status } }),
  ).pipe(Reactivity.mutation(["links"]));
});

/** A toast in words from the catalog; `link` names the link it is about. */
export interface LinkToast {
  readonly id: string;
  readonly title: Catalogs.MessageKey;
  readonly link?: Link.Link;
  readonly action?: Catalogs.MessageKey;
}

export const toasts: Atom.Writable<ReadonlyArray<LinkToast>> = Atom.make<ReadonlyArray<LinkToast>>(
  [],
).pipe(Atom.keepAlive);

export const toastMessages = (
  all: ReadonlyArray<LinkToast>,
  translator: Translator.Translator,
): ReadonlyArray<ToastMessage> =>
  all.map((toast) => ({
    id: toast.id,
    title: translator.t(toast.title),
    ...(toast.link === undefined ? {} : { description: LinkDisplay.title(toast.link, translator) }),
    ...(toast.action === undefined ? {} : { action: translator.t(toast.action) }),
  }));

const undoable = new Map<string, Link.LinkId>();
let toastCount = 0;

export const dismissToast = (registry: AtomRegistry.AtomRegistry, id: string): void => {
  undoable.delete(id);
  registry.update(toasts, (all) => all.filter((toast) => toast.id !== id));
};

export const undoTarget = (toastId: string): Link.LinkId | undefined => undoable.get(toastId);

export const toggleDone = SeeLaterApiClient.runtime.fn<Link.Link>()((link, get) =>
  Effect.gen(function* () {
    const status = LinkStatusActions.toggled(link);
    yield* SeeLaterApiClient.use((client) =>
      client.links.update({ params: { id: link.id }, payload: { status } }),
    ).pipe(Reactivity.mutation(["links"]));
    if (status === "done") {
      const id = `links-${++toastCount}`;
      undoable.set(id, link.id);
      get.registry.update(toasts, (all) => [
        ...all,
        { id, title: "links.toast.done", link, action: "links.toast.undo" } satisfies LinkToast,
      ]);
    }
    return status;
  }),
);

export const editLink = ApiAtoms.mutation(
  ["links"],
  (
    client,
    {
      id,
      title,
      tags,
    }: {
      readonly id: Link.LinkId;
      readonly title?: string;
      readonly tags: ReadonlyArray<Tag.TagName>;
    },
  ) =>
    client.links.update({
      params: { id },
      payload: title === undefined ? { tags } : { title, tags },
    }),
);

export const openOnDevice = ApiAtoms.mutation(
  ["devices"],
  (client, { deviceId, link }: { readonly deviceId: Device.DeviceId; readonly link: Link.Link }) =>
    client.devices.sendCommand({
      params: { id: deviceId },
      payload: {
        kind: "open-url",
        url: link.url,
        ...(link.space == null ? {} : { space: link.space }),
      },
    }),
);

export const sharing: Atom.Writable<Layer.Layer<Share.Share>> = Atom.make(Share.layer).pipe(
  Atom.keepAlive,
);

const sharingRuntime = Atom.runtime((get) => Layer.mergeAll(get(sharing), get(clipboard)));

export const shareLink = sharingRuntime.fn<{
  readonly link: Link.Link;
  readonly title: string;
}>()(({ link, title }, get) =>
  Effect.gen(function* () {
    const shared = yield* Share.Share.use((share) => share.share({ title, url: link.url })).pipe(
      Effect.as(true),
      Effect.catchTag("ShareError", (error) =>
        Effect.succeed(error.reason === "Aborted" ? true : false),
      ),
    );
    if (shared) return;
    yield* Clipboard.Clipboard.use((clipboard) => clipboard.writeString(link.url));
    const id = `links-${++toastCount}`;
    get.registry.update(toasts, (all) => [
      ...all,
      { id, title: "links.toast.copied" } satisfies LinkToast,
    ]);
  }),
);

export const similarQuery = (link: Link.Link): string | undefined => {
  const text = (link.title ?? link.summary ?? "").trim();
  return text === "" ? undefined : text.slice(0, similarQueryLength);
};

export const similarLimit = 4;
export const similarQueryLength = 300;

export const similar = Atom.family((key: string) => {
  const { id, q } = JSON.parse(key) as { readonly id: Link.LinkId; readonly q: string };
  return ApiAtoms.query(["links"], (client) =>
    client.search.search({ query: { q, mode: "semantic" } }).pipe(
      Effect.map((results) =>
        results.hits
          .map((hit) => hit.link)
          .filter((link) => link.id !== id)
          .slice(0, similarLimit),
      ),
    ),
  );
});

export const similarTo = (link: Link.Link) => {
  const q = similarQuery(link);
  return q === undefined ? undefined : similar(JSON.stringify({ id: link.id, q }));
};

export const undoDone = ApiAtoms.mutation(["links"], (client, id: Link.LinkId) =>
  Effect.asVoid(client.links.update({ params: { id }, payload: { status: "seen" } })),
);

export const saveRequested = ApiAtoms.mutation(["links"], (client, input: Link.SaveLinkInput) =>
  client.links.save({ payload: input }),
);

export const saveLink = ApiAtoms.mutation(["links"], (client, url: Link.Url) =>
  client.links.save({ payload: { url } }),
);

export interface PendingLink {
  readonly key: number;
  readonly url: Link.Url;
  readonly saved: boolean;
}

export const pending: Atom.Writable<ReadonlyArray<PendingLink>> = Atom.make<
  ReadonlyArray<PendingLink>
>([]).pipe(Atom.keepAlive);

let nextPendingKey = 0;

export const addPending = (registry: AtomRegistry.AtomRegistry, url: Link.Url): PendingLink => {
  const entry = { key: nextPendingKey++, url, saved: false };
  registry.update(pending, (all) => [entry, ...all]);
  return entry;
};

export const markSaved = (registry: AtomRegistry.AtomRegistry, key: number): void =>
  registry.update(pending, (all) =>
    all.map((entry) => (entry.key === key ? { ...entry, saved: true } : entry)),
  );

export const dropPending = (registry: AtomRegistry.AtomRegistry, key: number): void =>
  registry.update(pending, (all) => all.filter((entry) => entry.key !== key));

export const toSelect: Atom.Writable<Link.LinkId | undefined> = Atom.make<Link.LinkId | undefined>(
  undefined,
).pipe(Atom.keepAlive);

export const selectWhenListed = (registry: AtomRegistry.AtomRegistry, id: Link.LinkId): void =>
  registry.set(toSelect, id);

export const settlePending = (registry: AtomRegistry.AtomRegistry): void => {
  if (registry.get(pending).some((entry) => entry.saved)) {
    registry.update(pending, (all) => all.filter((entry) => !entry.saved));
  }
};

export const anySaved = ApiAtoms.query(["links"], (client) =>
  client.links
    .list({ query: { sort: "recent", limit: 1 } })
    .pipe(Effect.map((page) => page.items.length > 0)),
);

export const devices = ApiAtoms.query(["devices"], (client) => client.devices.list());

export const remove = ApiAtoms.mutation(["links"], (client, id: Link.LinkId) =>
  client.links.remove({ params: { id } }),
);

export const clipboard: Atom.Writable<Layer.Layer<Clipboard.Clipboard>> = Atom.make(
  WebPlatform.layerClipboard,
).pipe(Atom.keepAlive);

const clipboardRuntime = Atom.runtime((get) => get(clipboard));

export const copy = clipboardRuntime.fn((text: string) =>
  Effect.flatMap(Clipboard.Clipboard, (clipboard) => clipboard.writeString(text)),
);

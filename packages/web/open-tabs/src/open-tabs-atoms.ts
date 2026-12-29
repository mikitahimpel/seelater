import * as Clipboard from "@effect/platform-browser/Clipboard";
import * as LinksGroup from "@seelater/contracts-api/links";
import type * as TabsGroup from "@seelater/contracts-api/tabs";
import type * as Link from "@seelater/contracts-domain/link";
import * as ApiAtoms from "@seelater/web-api-client/api-atoms";
import * as LinkPatches from "@seelater/web-api-client/link-patches";
import { SeeLaterApiClient } from "@seelater/web-api-client/seelater-api-client";
import * as TabPatches from "@seelater/web-api-client/tab-patches";
import type * as Catalogs from "@seelater/web-i18n/catalogs";
import type * as Translator from "@seelater/web-i18n/translator";
import * as TranslatorAtom from "@seelater/web-i18n/translator-atom";
import * as WebPlatform from "@seelater/web-platform/live";
import type { ToastMessage } from "@seelater/web-ui/toast-message";
import * as Cause from "effect/Cause";
import * as DateTime from "effect/DateTime";
import * as Deferred from "effect/Deferred";
import * as Duration from "effect/Duration";
import * as Effect from "effect/Effect";
import type * as Layer from "effect/Layer";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import * as Atom from "effect/reactivity/Atom";
import type * as AtomRegistry from "effect/reactivity/AtomRegistry";
import * as Reactivity from "effect/reactivity/Reactivity";
import * as OpenTabsView from "./open-tabs-view.ts";

export const tabs = ApiAtoms.query(["tabs"], (client) => client.tabs.list());

const gapsAsked = new WeakMap<AtomRegistry.AtomRegistry, number>();

const askAfterGap: Atom.Atom<number> = Atom.make((get) => {
  const count = get(TabPatches.gaps);
  const asked = gapsAsked.get(get.registry);
  gapsAsked.set(get.registry, count);
  if (asked !== undefined && asked !== count) get.registry.refresh(tabs);
  return count;
});

export const live: Atom.Atom<AsyncResult.AsyncResult<TabsGroup.AllTabs, unknown>> = Atom.make(
  (get) => {
    get(askAfterGap);
    return AsyncResult.map(get(tabs), (all) =>
      TabPatches.apply(all, get(TabPatches.state), get(TabPatches.devices)),
    );
  },
);

export const justSaved: Atom.Writable<OpenTabsView.SavedIndex> = Atom.make<OpenTabsView.SavedIndex>(
  new Map(),
).pipe(Atom.keepAlive);

export const hidden: Atom.Writable<ReadonlyArray<OpenTabsView.Hidden>> = Atom.make<
  ReadonlyArray<OpenTabsView.Hidden>
>([]).pipe(Atom.keepAlive);

export const toasts: Atom.Writable<ReadonlyArray<ToastMessage>> = Atom.make<
  ReadonlyArray<ToastMessage>
>([]).pipe(Atom.keepAlive);

export const dismissToast = (registry: AtomRegistry.AtomRegistry, id: string): void =>
  registry.update(toasts, (all) => all.filter((toast) => toast.id !== id));

let toastCount = 0;
const toast = (registry: AtomRegistry.AtomRegistry, message: Omit<ToastMessage, "id">): string => {
  const id = `open-tabs-${++toastCount}`;
  registry.update(toasts, (all) => [...all, { ...message, id }]);
  return id;
};

const saved: Atom.Atom<OpenTabsView.SavedOverlay> = Atom.make((get) => {
  const streamed: Array<Link.Link> = [];
  const deleted = new Set<string>();
  for (const [id, patch] of get(LinkPatches.state)) {
    if (patch._tag === "Updated") streamed.push(patch.link);
    else deleted.add(id);
  }
  const index = new Map([...OpenTabsView.savedIndex(streamed.reverse()), ...get(justSaved)]);
  return { index, deleted };
});

export const tickMillis = 60_000;

const now: Atom.Atom<DateTime.Utc> = Atom.make((get) => {
  get(live);
  const timer = setInterval(() => get.setSelf(DateTime.nowUnsafe()), tickMillis);
  get.addFinalizer(() => clearInterval(timer));
  return DateTime.nowUnsafe();
});

export const view: Atom.Atom<
  AsyncResult.AsyncResult<ReadonlyArray<OpenTabsView.DeviceGroup>, unknown>
> = Atom.make((get) =>
  AsyncResult.map(get(live), (all) =>
    OpenTabsView.group(all, {
      hidden: get(hidden),
      saved: get(saved),
      now: get(now),
      translator: get(TranslatorAtom.current),
    }),
  ),
);

export const query: Atom.Writable<string> = Atom.make("");

export type Grouping = "device" | "topic";

export const grouping: Atom.Writable<Grouping> = Atom.make<Grouping>("device").pipe(Atom.keepAlive);

export const olderOnly: Atom.Writable<boolean> = Atom.make(false).pipe(Atom.keepAlive);

export const sections: Atom.Atom<
  AsyncResult.AsyncResult<ReadonlyArray<OpenTabsView.Section>, unknown>
> = Atom.make((get) =>
  AsyncResult.map(get(view), (groups) => {
    const searched = OpenTabsView.search(groups, get(query));
    const shown = get(olderOnly) ? OpenTabsView.onlyOlder(searched) : searched;
    const translator = get(TranslatorAtom.current);
    return get(grouping) === "topic"
      ? OpenTabsView.topicSections(shown, translator)
      : OpenTabsView.sections(shown, get(now), translator);
  }),
);

export const folded: Atom.Writable<ReadonlySet<string>> = Atom.make<ReadonlySet<string>>(
  new Set<string>(),
).pipe(Atom.keepAlive);

export const closeDelay: Atom.Writable<Duration.Duration> = Atom.make(Duration.seconds(5)).pipe(
  Atom.keepAlive,
);

const pendingCloses = new WeakMap<
  AtomRegistry.AtomRegistry,
  Map<string, Deferred.Deferred<void>>
>();

export const undoClose = (registry: AtomRegistry.AtomRegistry, toastId: string): void => {
  const pending = pendingCloses.get(registry)?.get(toastId);
  if (pending !== undefined) Deferred.doneUnsafe(pending, Effect.void);
};

const closeFailure = (cause: Cause.Cause<unknown>): string | undefined => {
  const error = Cause.findErrorOption(cause);
  if (error._tag === "None") return undefined;
  const value: unknown = error.value;
  const isConflict =
    typeof value === "object" && value !== null && "_tag" in value && value._tag === "Conflict";
  return isConflict && "message" in value && typeof value.message === "string"
    ? value.message
    : undefined;
};

interface DelayedTabAction<A> {
  readonly toastTitle: (tab: OpenTabsView.TabRow, translator: Translator.Translator) => string;
  readonly failureTitle: Catalogs.MessageKey;
  readonly hides: (tab: OpenTabsView.TabRow) => boolean;
  readonly invalidates: ApiAtoms.Keys;
  readonly send: (client: ApiAtoms.Client, tab: OpenTabsView.TabRow) => Effect.Effect<A, unknown>;
}

const delayed = <A>(action: DelayedTabAction<A>) =>
  SeeLaterApiClient.runtime
    .fn<OpenTabsView.TabRow>()(
      (tab, get) =>
        Effect.gen(function* () {
          const registry = get.registry;
          const translator = registry.get(TranslatorAtom.current);
          const entry: OpenTabsView.Hidden = {
            deviceId: tab.deviceId,
            url: tab.url,
            since: yield* DateTime.now,
          };
          const show = () =>
            registry.update(hidden, (all) => all.filter((other) => other !== entry));
          if (action.hides(tab)) registry.update(hidden, (all) => [...all, entry]);

          const delay = registry.get(closeDelay);
          const undone = yield* Deferred.make<void>();
          const id = toast(registry, {
            title: action.toastTitle(tab, translator),
            description: tab.title ?? tab.url,
            action: translator.t("tabs.toast.undo"),
            duration: Duration.toMillis(delay),
          });
          let pending = pendingCloses.get(registry);
          if (pending === undefined) pendingCloses.set(registry, (pending = new Map()));
          pending.set(id, undone);
          const waited = yield* Effect.raceFirst(
            Effect.as(Effect.sleep(delay), "send" as const),
            Effect.as(Deferred.await(undone), "undo" as const),
          ).pipe(Effect.ensuring(Effect.sync(() => pendingCloses.get(registry)?.delete(id))));
          dismissToast(registry, id);
          if (waited === "undo") {
            show();
            return null;
          }
          return yield* SeeLaterApiClient.use((client) => action.send(client, tab)).pipe(
            Reactivity.mutation(action.invalidates),
            Effect.onError((cause) =>
              Effect.sync(() => {
                show();
                toast(registry, {
                  title: translator.t(action.failureTitle),
                  description: closeFailure(cause) ?? tab.title ?? tab.url,
                  variant: "destructive",
                });
              }),
            ),
          );
        }),
      { concurrent: true },
    )
    .pipe(Atom.keepAlive);

export const closeOnDevice = delayed({
  toastTitle: (tab, translator) => translator.t("tabs.toast.closingOn", { device: tab.deviceName }),
  failureTitle: "tabs.toast.closeFailed",
  hides: () => true,
  invalidates: ["tabs"],
  send: (client, tab) =>
    client.devices.sendCommand({
      params: { id: tab.deviceId },
      payload: { kind: "close-tab", url: tab.url },
    }),
});

export const markDone = delayed({
  toastTitle: (tab, translator) =>
    tab.controlled
      ? translator.t("tabs.toast.doneOn", { device: tab.deviceName })
      : translator.t("tabs.toast.done"),
  failureTitle: "tabs.toast.doneFailed",
  hides: (tab) => tab.controlled,
  invalidates: ["tabs", "links"],
  send: (client, tab) =>
    client.tabs.archive({
      payload: {
        deviceId: tab.deviceId,
        url: tab.url,
        ...(tab.title ? { title: tab.title.slice(0, 1000) } : {}),
        ...(tab.space === null ? {} : { space: tab.space }),
      },
    }),
});

export const closeGroup = SeeLaterApiClient.runtime
  .fn<ReadonlyArray<OpenTabsView.TabRow>>()(
    (all, get) =>
      Effect.gen(function* () {
        const registry = get.registry;
        const translator = registry.get(TranslatorAtom.current);
        const tabs = OpenTabsView.closable(all);
        if (tabs.length === 0) return 0;
        const since = yield* DateTime.now;
        const entries = tabs.map((tab): OpenTabsView.Hidden => ({
          deviceId: tab.deviceId,
          url: tab.url,
          since,
        }));
        const show = () =>
          registry.update(hidden, (current) => current.filter((other) => !entries.includes(other)));
        registry.update(hidden, (current) => [...current, ...entries]);

        const delay = registry.get(closeDelay);
        const undone = yield* Deferred.make<void>();
        const id = toast(registry, {
          title: translator.t("tabs.toast.closing", { count: tabs.length }),
          action: translator.t("tabs.toast.undo"),
          duration: Duration.toMillis(delay),
        });
        let pending = pendingCloses.get(registry);
        if (pending === undefined) pendingCloses.set(registry, (pending = new Map()));
        pending.set(id, undone);
        const waited = yield* Effect.raceFirst(
          Effect.as(Effect.sleep(delay), "send" as const),
          Effect.as(Deferred.await(undone), "undo" as const),
        ).pipe(Effect.ensuring(Effect.sync(() => pendingCloses.get(registry)?.delete(id))));
        dismissToast(registry, id);
        if (waited === "undo") {
          show();
          return 0;
        }
        yield* Effect.forEach(
          tabs,
          (tab) =>
            SeeLaterApiClient.use((client) =>
              client.devices.sendCommand({
                params: { id: tab.deviceId },
                payload: { kind: "close-tab", url: tab.url },
              }),
            ),
          { concurrency: 4 },
        ).pipe(
          Reactivity.mutation(["tabs"]),
          Effect.onError(() =>
            Effect.sync(() => {
              show();
              toast(registry, {
                title: translator.t("tabs.toast.closeAllFailed"),
                variant: "destructive",
              });
            }),
          ),
        );
        return tabs.length;
      }),
    { concurrent: true },
  )
  .pipe(Atom.keepAlive);

const saveInput = (tab: OpenTabsView.TabRow): Link.SaveLinkInput => ({
  url: tab.url,
  ...(tab.title ? { title: tab.title.slice(0, 1000) } : {}),
  ...(tab.space === null ? {} : { space: tab.space }),
  deviceId: tab.deviceId,
});

const createdBySave = new Map<
  string,
  ReadonlyArray<{ readonly id: Link.LinkId; readonly key: string }>
>();

export const isSaveToast = (toastId: string): boolean => createdBySave.has(toastId);

export const undoSave = SeeLaterApiClient.runtime.fn<string>()((toastId, get) =>
  Effect.gen(function* () {
    const created = createdBySave.get(toastId);
    if (created === undefined) return;
    createdBySave.delete(toastId);
    dismissToast(get.registry, toastId);
    get.registry.update(justSaved, (all) => {
      const next = new Map(all);
      for (const link of created) next.delete(link.key);
      return next;
    });
    yield* Effect.forEach(
      created,
      (link) =>
        SeeLaterApiClient.use((client) => client.links.remove({ params: { id: link.id } })).pipe(
          Effect.ignore,
        ),
      { concurrency: 4 },
    ).pipe(Reactivity.mutation(["links"]));
  }),
);

export const save = SeeLaterApiClient.runtime.fn<ReadonlyArray<OpenTabsView.TabRow>>()(
  (tabs, get) =>
    Effect.gen(function* () {
      const registry = get.registry;
      const translator = registry.get(TranslatorAtom.current);
      const fresh = new Map<string, OpenTabsView.TabRow>();
      for (const tab of tabs) {
        const key = OpenTabsView.pageKey(tab.url);
        if (tab.saved === null && !fresh.has(key)) fresh.set(key, tab);
      }
      const wanted = [...fresh.values()].slice(0, LinksGroup.maxBatchSize);
      const left = fresh.size - wanted.length;
      if (wanted.length === 0) return 0;
      const links = yield* SeeLaterApiClient.use((client) =>
        wanted.length === 1
          ? Effect.map(client.links.save({ payload: saveInput(wanted[0]!) }), (link) => [link])
          : Effect.map(
              client.links.saveBatch({ payload: { links: wanted.map(saveInput) } }),
              (answer) => answer.links,
            ),
      ).pipe(
        Reactivity.mutation(["links"]),
        Effect.onError(() =>
          Effect.sync(() =>
            toast(registry, {
              title: translator.t("tabs.toast.saveFailed", { count: wanted.length }),
              ...(wanted.length === 1 ? { description: wanted[0]!.title ?? wanted[0]!.url } : {}),
              variant: "destructive",
            }),
          ),
        ),
      );
      registry.update(justSaved, (all) => {
        const next = new Map(all);
        wanted.forEach((tab, index) => {
          const link = links[index];
          if (link !== undefined) {
            next.set(OpenTabsView.pageKey(tab.url), { id: link.id, imageUrl: link.imageUrl });
          }
        });
        return next;
      });
      if (wanted.length > 1) {
        const created = links.map((link, index) => ({
          id: link.id,
          key: OpenTabsView.pageKey(wanted[index]!.url),
        }));
        const id = toast(registry, {
          title: translator.t("tabs.toast.saved", { count: wanted.length }),
          ...(left > 0
            ? { description: translator.t("tabs.toast.savedLeft", { count: left }) }
            : {}),
          ...(created.length > 0
            ? {
                action: translator.t("tabs.toast.undo"),
                duration: Duration.toMillis(registry.get(closeDelay)),
              }
            : {}),
        });
        if (created.length > 0) createdBySave.set(id, created);
      }
      return wanted.length;
    }),
  { concurrent: true },
);

export const clipboard: Atom.Writable<Layer.Layer<Clipboard.Clipboard>> = Atom.make(
  WebPlatform.layerClipboard,
).pipe(Atom.keepAlive);

const clipboardRuntime = Atom.runtime((get) => get(clipboard));

export const copy = clipboardRuntime.fn((url: string, get) =>
  Effect.flatMap(Clipboard.Clipboard, (clipboard) => clipboard.writeString(url)).pipe(
    Effect.matchEffect({
      onSuccess: () =>
        Effect.sync(() =>
          toast(get.registry, {
            title: get.registry.get(TranslatorAtom.current).t("tabs.toast.copied"),
          }),
        ),
      onFailure: () =>
        Effect.sync(() =>
          toast(get.registry, {
            title: get.registry.get(TranslatorAtom.current).t("tabs.toast.copyFailed"),
            variant: "destructive",
          }),
        ),
    }),
  ),
);

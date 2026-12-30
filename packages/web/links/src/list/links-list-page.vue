<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import * as AtomVue from "@effect/atom-vue";
import type * as Catalogs from "@seelater/web-i18n/catalogs";
import { Inbox } from "@lucide/vue";
import type * as Link from "@seelater/contracts-domain/link";
import type * as Space from "@seelater/contracts-domain/space";
import type * as Tag from "@seelater/contracts-domain/tag";
import * as ApiAtoms from "@seelater/web-api-client/api-atoms";
import * as LinkQuery from "@seelater/web-search/link-query";
import SearchBar from "@seelater/web-search/search-bar";
import * as SearchAtoms from "@seelater/web-search/search-atoms";
import type * as SearchRequest from "@seelater/web-search/search-request";
import * as SearchRoute from "@seelater/web-search/search-route";
import { useSearchResults } from "@seelater/web-search/use-search-results";
import StartSavingCard from "@seelater/web-settings/start-saving-card";
import Toaster from "@seelater/web-ui/toaster";
import Button from "@seelater/web-ui/button";
import EmptyState from "@seelater/web-ui/empty-state";
import ErrorState from "@seelater/web-ui/error-state";
import Kbd from "@seelater/web-ui/kbd";
import GroupHeader from "@seelater/web-ui/group-header";
import MediaRow from "@seelater/web-ui/media-row";
import MediaRowTitle from "@seelater/web-ui/media-row-title";
import MediaThumb from "@seelater/web-ui/media-thumb";
import PageHeader from "@seelater/web-ui/page-header";
import MediaRowSkeleton from "@seelater/web-ui/media-row-skeleton";
import { useDelayedLoading, useRevealed } from "@seelater/web-ui/use-delayed-loading";
import * as DateTime from "effect/DateTime";
import * as Exit from "effect/Exit";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import * as Atom from "effect/reactivity/Atom";
import {
  computed,
  nextTick,
  onActivated,
  onDeactivated,
  onMounted,
  ref,
  shallowRef,
  useTemplateRef,
  watch,
} from "vue";
import { useRoute, useRouter } from "vue-router";
import * as LinksAtoms from "../links-atoms.ts";
import * as InboxShortcuts from "./inbox-shortcuts.ts";
import * as KeepPlace from "./keep-place.ts";
import * as LinkDays from "./link-days.ts";
import LinkRow from "./link-row.vue";
import LinksFilters from "./links-filters.vue";
import LoadMore from "./load-more.vue";
import * as SavedRead from "./saved-read.ts";

const i18n = useI18n();

const registry = AtomVue.injectRegistry();
const route = useRoute();
const router = useRouter();

// The shell keeps this page alive while another page shows: meanwhile it holds on to its own
// query instead of reading that page's.
const query = shallowRef(route.query);
watch(
  () => route.query,
  (next) => {
    if (route.name === "links") query.value = next;
  },
  { flush: "sync" },
);

const filters = computed(() => LinksAtoms.fromQuery(query.value));
const setFilters = (next: LinksAtoms.Filters) =>
  router.replace({ query: LinksAtoms.toQuery(next) });

const search = computed(() => SearchRoute.fromQuery(query.value));
const searching = computed(() => SearchRoute.searching(search.value));

const linkUrl = computed(() => LinkQuery.url(search.value.q));
const lookup = AtomVue.useAtomValue(() => SearchAtoms.lookup(linkUrl.value));
const namedLink = computed((): Link.Link | "waiting" | null => {
  const answer = lookup.value;
  if (answer === null || AsyncResult.isFailure(answer)) return null;
  if (AsyncResult.isInitial(answer)) return "waiting";
  return answer.value;
});
const savedLine = computed(() => {
  const link = namedLink.value;
  if (link === "waiting") return i18n.t("links.inbox.lookingUp");
  return link === null
    ? undefined
    : i18n.t("links.inbox.savedOn", { day: formatDay(link.createdAt) });
});

const form = computed<SearchRequest.Form>(() => ({
  ...search.value,
  q: namedLink.value === null ? search.value.q : "",
  type: filters.value.type ?? "",
  tag: filters.value.tag ?? "",
  space: filters.value.space ?? "",
}));
const found = useSearchResults(() => form.value);
const setSearch = (next: SearchRequest.Form) =>
  router.replace({
    query: SearchRoute.withState(
      LinksAtoms.toQuery({
        ...filters.value,
        type: next.type === "" ? undefined : next.type,
        tag: next.tag === "" ? undefined : filters.value.tag,
        space: next.space === "" ? undefined : filters.value.space,
      }),
      next,
    ),
  });
const tagTo = (tag: Tag.TagName) => ({
  name: "links",
  query: SearchRoute.withState(LinksAtoms.toQuery({ ...filters.value, tag }), search.value),
});
const spaceTo = (space: Space.SpaceName) => ({
  name: "links",
  query: SearchRoute.withState(LinksAtoms.toQuery({ ...filters.value, space }), search.value),
});
const remember = AtomVue.useAtomSet(() => SearchAtoms.remember);
const opened = () => {
  if (searching.value) remember(search.value.q);
};

const zone = DateTime.zoneMakeLocal();
const formatDay = (date: DateTime.Utc) =>
  DateTime.format(DateTime.setZone(date, zone), { dateStyle: "medium", locale: i18n.language });

const [result, pull] = AtomVue.useAtom(() => LinksAtoms.feed(filters.value));

const feedView = computed(() =>
  AsyncResult.match(result.value, {
    onInitial: () => ({ state: "loading" as const }),
    onFailure: (failure) =>
      failure.cause.reasons.some(
        (reason) => reason._tag === "Fail" && reason.error._tag === "NoSuchElementError",
      )
        ? { state: "empty" as const }
        : { state: "error" as const },
    onSuccess: ({ value, waiting }) => {
      const links = value.items.filter((link) => LinksAtoms.shows(filters.value, link));
      return links.length === 0 && value.done
        ? { state: "empty" as const }
        : { state: "links" as const, links, done: value.done, waiting, now: DateTime.nowUnsafe() };
    },
  }),
);

const view = computed(() => {
  if (!searching.value) return feedView.value;
  const named = namedLink.value;
  if (named === "waiting") return { state: "loading" as const };
  if (named !== null) {
    return {
      state: "links" as const,
      links: [named],
      done: true,
      waiting: false,
      now: DateTime.nowUnsafe(),
    };
  }
  if (found.failed.value) return { state: "error" as const };
  const hits = found.hits.value;
  if (hits === null) return { state: "loading" as const };
  if (hits.length === 0) return { state: "empty" as const };
  return {
    state: "links" as const,
    links: hits.map((hit) => hit.link),
    done: true,
    waiting: found.waiting.value,
    now: DateTime.nowUnsafe(),
  };
});

const loading = useDelayedLoading(() => view.value.state === "loading");
const revealed = useRevealed(loading);
const skeletonRows = 6;
const retry = () =>
  searching.value ? found.retry() : registry.refresh(LinksAtoms.feed(filters.value));

const links = computed(() => (view.value.state === "links" ? view.value.links : []));
const groups = computed(() =>
  view.value.state === "links"
    ? LinkDays.groupByDay(view.value.links, view.value.now, zone, i18n)
    : [],
);

const page = useTemplateRef<HTMLElement>("page");
watch(
  () => links.value.map((link) => link.id as string),
  (now, before) => {
    const root = page.value;
    if (root === null || searching.value || !KeepPlace.isInsert(before, now)) return;
    const tops = KeepPlace.measure(root);
    void nextTick(() => KeepPlace.slide(root, tops));
  },
  { flush: "pre" },
);

const recent = AtomVue.useAtomValue(() => SavedRead.recent);
const history = computed(() =>
  AsyncResult.isSuccess(recent.value)
    ? SavedRead.history(recent.value.value.links, recent.value.value.now, zone)
    : undefined,
);

const subtitle = computed(() =>
  history.value === undefined || history.value.saved === 0
    ? ""
    : SavedRead.headline(history.value, i18n),
);

const filtered = computed(
  () =>
    filters.value.tag !== undefined ||
    filters.value.type !== undefined ||
    filters.value.space !== undefined,
);

const allPending = AtomVue.useAtomValue(() => LinksAtoms.pending);
const pending = computed(() =>
  filtered.value || searching.value
    ? []
    : allPending.value.filter((entry) => !links.value.some((link) => link.url === entry.url)),
);
watch([result, allPending], ([now]) => {
  if (!now.waiting && !AsyncResult.isInitial(now)) LinksAtoms.settlePending(registry);
});

const anySaved = AtomVue.useAtomValue(() => LinksAtoms.anySaved);
const firstRun = computed(
  () =>
    view.value.state === "empty" &&
    !searching.value &&
    !filtered.value &&
    AsyncResult.isSuccess(anySaved.value) &&
    !anySaved.value.value &&
    pending.value.length === 0,
);

const devices = AtomVue.useAtomValue(() => LinksAtoms.devices);
const deviceNames = computed(
  () =>
    new Map(
      AsyncResult.isSuccess(devices.value)
        ? devices.value.value.map((device) => [device.id as string, device.name])
        : [],
    ),
);
const deviceName = (link: Link.Link) =>
  link.sourceDeviceId === null ? undefined : deviceNames.value.get(link.sourceDeviceId);

const deviceOptions = computed(() =>
  [...deviceNames.value].map(([value, label]) => ({ value, label })),
);

type EmptyMessages = {
  readonly title: Catalogs.MessageKey;
  readonly description: Catalogs.MessageKey;
};

const emptyFeeds: Readonly<Record<LinksAtoms.Feed, EmptyMessages>> = {
  inbox: { title: "links.empty.inbox.title", description: "links.empty.inbox.description" },
  new: { title: "links.empty.new.title", description: "links.empty.new.description" },
  seen: { title: "links.empty.seen.title", description: "links.empty.seen.description" },
  done: { title: "links.empty.done.title", description: "links.empty.done.description" },
};

const emptySearch: EmptyMessages = {
  title: "links.empty.search.title",
  description: "links.empty.search.description",
};

const emptyFiltered: EmptyMessages = {
  title: "links.empty.filtered.title",
  description: "links.empty.filtered.description",
};

const empty = computed(() => {
  const messages = searching.value
    ? emptySearch
    : filtered.value
      ? emptyFiltered
      : emptyFeeds[filters.value.feed];
  return { title: i18n.t(messages.title), description: i18n.t(messages.description) };
});

const selectedId = ref<Link.LinkId | undefined>(undefined);
watch(filters, () => (selectedId.value = undefined));
const selectedIndex = computed(() => links.value.findIndex((link) => link.id === selectedId.value));
let lastIndex = -1;
watch(links, (now) => {
  if (selectedId.value === undefined || selectedIndex.value !== -1) return;
  selectedId.value = now[Math.min(lastIndex, now.length - 1)]?.id;
});
watch(selectedIndex, (index) => {
  if (index !== -1) lastIndex = index;
});

const list = useTemplateRef<HTMLElement>("list");
const select = (index: number) => {
  const link = links.value[index];
  if (link === undefined) return;
  selectedId.value = link.id;
  if (index === links.value.length - 1 && view.value.state === "links" && !view.value.done) pull();
  void nextTick(() =>
    list.value?.querySelector("[data-state=selected]")?.scrollIntoView?.({ block: "nearest" }),
  );
};

const toSelect = AtomVue.useAtomValue(() => LinksAtoms.toSelect);
watch(
  [links, toSelect],
  ([now, id]) => {
    if (id === undefined || searching.value) return;
    const index = now.findIndex((link) => link.id === id);
    if (index === -1) return;
    registry.set(LinksAtoms.toSelect, undefined);
    select(index);
  },
  { flush: "post" },
);

const toggleDone = AtomVue.useAtomSet(() => LinksAtoms.toggleDone, { mode: "promiseExit" });
const failed = ref(false);
const done = async (link: Link.Link) => {
  failed.value = Exit.isFailure(await toggleDone(link));
};

const linkToasts = AtomVue.useAtomValue(() => LinksAtoms.toasts);
const toasts = computed(() => LinksAtoms.toastMessages(linkToasts.value, i18n));
const dismiss = (id: string) => LinksAtoms.dismissToast(registry, id);
const undoDone = AtomVue.useAtomSet(() => LinksAtoms.undoDone);
const undo = (toastId: string) => {
  const id = LinksAtoms.undoTarget(toastId);
  if (id !== undefined) undoDone(id);
};

const run = (command: InboxShortcuts.Command) => {
  const index = selectedIndex.value;
  const link = links.value[index];
  switch (command) {
    case "next":
      return select(index + 1);
    case "previous":
      return select(index === -1 ? 0 : Math.max(0, index - 1));
    case "open":
      if (link) opened();
      return link && router.push({ name: "link-details", params: { id: link.id } });
    case "done":
      return link && done(link);
  }
};

const listen = AtomVue.useAtomSet(() => InboxShortcuts.listen);
// Keys reach the page only while it shows. Kept alive, it builds no query again when it shows:
// it asks again for whatever is stale, as a fresh mount would.
onMounted(() => listen({ run }));
onActivated(() => {
  listen({ run });
  ApiAtoms.prefetch(registry, [
    LinksAtoms.feed(filters.value),
    LinksAtoms.anySaved,
    LinksAtoms.devices,
    SavedRead.recent,
  ]);
});
onDeactivated(() => listen(Atom.Interrupt));
</script>

<template>
  <section ref="page" class="flex flex-col gap-6">
    <PageHeader :title="i18n.t('links.inbox.title')" :subtitle="subtitle" />

    <p
      v-if="searching && savedLine !== undefined"
      class="text-body text-muted-foreground"
      data-slot="saved-line"
      role="status"
    >
      {{ savedLine }}
    </p>
    <SearchBar
      v-else-if="searching"
      :form="form"
      :count="found.waiting.value ? undefined : found.hits.value?.length"
      :waiting="found.waiting.value"
      :devices="deviceOptions"
      @change="setSearch"
    />
    <LinksFilters v-else :filters="filters" @change="setFilters" />

    <ul v-if="pending.length > 0" class="flex flex-col">
      <MediaRow v-for="link in pending" :key="link.key" as="li" data-slot="pending-link">
        <template #thumb><MediaThumb :url="link.url" /></template>
        <template #title>
          <MediaRowTitle :stretch="false" v-bind="{ title: link.url }">{{
            link.url
          }}</MediaRowTitle>
        </template>
        <template #meta
          ><span>{{ i18n.t("links.pending") }}</span></template
        >
        <template #tags />
      </MediaRow>
    </ul>

    <div v-if="loading" class="flex flex-col gap-8" aria-busy="true" data-state="loading">
      <ul v-if="searching" class="flex flex-col">
        <MediaRowSkeleton v-for="n in skeletonRows" :key="n" as="li" tags :index="n" />
      </ul>
      <section v-else class="flex flex-col gap-2">
        <GroupHeader placeholder />
        <ul class="flex flex-col">
          <MediaRowSkeleton v-for="n in skeletonRows" :key="n" as="li" tags :index="n" />
        </ul>
      </section>
    </div>
    <div v-else-if="view.state === 'loading'" aria-busy="true" />
    <StartSavingCard v-else-if="firstRun" scenario="links" />
    <EmptyState
      v-else-if="view.state === 'empty' && pending.length === 0 && !AsyncResult.isInitial(anySaved)"
      :title="empty.title"
      :description="empty.description"
    >
      <template #icon><Inbox /></template>
      <template v-if="filtered && !searching" #action>
        <Button as-child>
          <button
            type="button"
            data-action="clear-filters"
            @click="setFilters({ ...filters, tag: undefined, type: undefined, space: undefined })"
          >
            {{ i18n.t("links.filters.clear") }}
          </button>
        </Button>
      </template>
    </EmptyState>
    <ErrorState
      v-else-if="view.state === 'error'"
      :title="i18n.t(searching ? 'links.inbox.searchFailed' : 'links.inbox.loadFailed')"
      @retry="retry"
    />
    <template v-else-if="view.state === 'links'">
      <p v-if="failed" role="alert" class="text-meta text-destructive">
        {{ i18n.t("links.failed") }}
      </p>
      <ul
        v-if="searching"
        ref="list"
        class="flex flex-col"
        :class="revealed && 'content-in'"
        :aria-label="i18n.t('links.inbox.results')"
        data-slot="search-results"
      >
        <LinkRow
          v-for="link in view.links"
          :key="link.id"
          :link="link"
          :selected="link.id === selectedId"
          :device="deviceName(link)"
          :now="view.now"
          :tag-to="tagTo"
          :space-to="spaceTo"
          :highlight="found.highlight.value"
          @select="selectedId = link.id"
          @open="opened"
        />
      </ul>
      <div v-else ref="list" class="flex flex-col gap-8" :class="revealed && 'content-in'">
        <section
          v-for="group in groups"
          :key="group.key"
          data-slot="link-day"
          class="flex flex-col gap-2"
        >
          <GroupHeader :title="group.label" :count="group.links.length" />
          <ul class="flex flex-col">
            <LinkRow
              v-for="link in group.links"
              :key="link.id"
              :link="link"
              :selected="link.id === selectedId"
              :device="deviceName(link)"
              :now="view.now"
              :tag-to="tagTo"
              :space-to="spaceTo"
              @select="selectedId = link.id"
            />
          </ul>
        </section>
      </div>
      <LoadMore v-if="!view.done" data-keep-place :loading="view.waiting" @more="pull()" />
      <p
        data-keep-place
        class="hidden flex-wrap items-center gap-x-4 gap-y-2 text-meta text-muted-foreground sm:flex"
      >
        <span class="flex items-center gap-1"
          ><Kbd>↑</Kbd><Kbd>↓</Kbd> {{ i18n.t("links.keys.select") }}</span
        >
        <span class="flex items-center gap-1"><Kbd>↵</Kbd> {{ i18n.t("links.keys.open") }}</span>
        <span class="flex items-center gap-1"
          ><Kbd>E</Kbd> {{ i18n.t("links.keys.or") }} <Kbd>D</Kbd>
          {{ i18n.t("links.keys.done") }}</span
        >
      </p>
    </template>
    <Toaster :toasts="toasts" @dismiss="dismiss" @action="undo" />
  </section>
</template>

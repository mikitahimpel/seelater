<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import { injectRegistry, useAtomSet, useAtomValue } from "@effect/atom-vue";
import { Check, Clock, Hash, History, Plus, Sparkles, X } from "@lucide/vue";
import type * as Link from "@seelater/contracts-domain/link";
import Button from "@seelater/web-ui/button";
import FieldPopup from "@seelater/web-ui/field-popup";
import FieldPopupHeading from "@seelater/web-ui/field-popup-heading";
import FieldPopupItem from "@seelater/web-ui/field-popup-item";
import Kbd from "@seelater/web-ui/kbd";
import SearchField from "@seelater/web-ui/search-field";
import * as Effect from "effect/Effect";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import * as AtomRegistry from "effect/reactivity/AtomRegistry";
import { computed, onBeforeUnmount, ref, useId, watch } from "vue";
import { useRoute, useRouter } from "vue-router";
import * as DateTime from "effect/DateTime";
import * as LinkQuery from "./link-query.ts";
import * as SearchAtoms from "./search-atoms.ts";
import * as SearchHome from "./search-home.ts";
import * as SearchIntent from "./search-intent.ts";
import * as SearchRoute from "./search-route.ts";

const i18n = useI18n();

const props = defineProps<{
  save: (url: Link.Url) => Promise<boolean>;
}>();

const registry = injectRegistry();
const route = useRoute();
const router = useRouter();

const resultsRoute = "links";
const onResults = computed(() => route.name === resultsRoute);
const urlQ = computed(() => (onResults.value ? SearchRoute.fromQuery(route.query).q : ""));

const text = ref(urlQ.value);
let timer: ReturnType<typeof setTimeout> | undefined;
let writing = 0;
const stopTimer = () => {
  if (timer !== undefined) clearTimeout(timer);
  timer = undefined;
};
onBeforeUnmount(stopTimer);

watch(
  urlQ,
  (q) => {
    if (writing === 0 && timer === undefined && q !== text.value) text.value = q;
  },
  { flush: "sync" },
);

const write = (q: string) => {
  stopTimer();
  const blank = q.trim() === "";
  if (blank ? urlQ.value === "" : onResults.value && urlQ.value === q) return;
  const location = {
    name: resultsRoute,
    query: SearchRoute.withQ(onResults.value ? route.query : {}, blank ? "" : q),
  };
  writing++;
  void (urlQ.value === "" ? router.push(location) : router.replace(location)).finally(
    () => writing--,
  );
};

const flush = () => {
  if (timer !== undefined) write(text.value);
};

const problem = ref<string>();

const onInput = (value: string) => {
  text.value = value;
  problem.value = undefined;
  stopTimer();
  timer = setTimeout(() => write(text.value), SearchAtoms.debounceMillis);
};

const recent = useAtomValue(() => SearchAtoms.recent);
const remember = useAtomSet(() => SearchAtoms.remember);
const forget = useAtomSet(() => SearchAtoms.forget);

const maxSuggestions = 6;
const suggestions = computed(() =>
  (AsyncResult.isSuccess(recent.value) ? recent.value.value : []).slice(0, maxSuggestions),
);

const homeLinks = useAtomValue(() => SearchAtoms.home);
const knownDevices = useAtomValue(() => SearchAtoms.knownDevices);
const knownSpaces = useAtomValue(() => SearchAtoms.knownSpaces);
const links = computed(() => (AsyncResult.isSuccess(homeLinks.value) ? homeLinks.value.value : []));
const known = computed<SearchIntent.Known>(() => ({
  devices: AsyncResult.isSuccess(knownDevices.value)
    ? knownDevices.value.value.map((device) => ({ id: device.id, name: device.name }))
    : [],
  spaces: AsyncResult.isSuccess(knownSpaces.value)
    ? knownSpaces.value.value.map((space) => space.name)
    : [],
  tags: SearchHome.topics(links.value, Number.POSITIVE_INFINITY).map((topic) => topic.name),
}));

type HomeItem =
  | { readonly kind: "recent"; readonly query: string }
  | { readonly kind: "topic"; readonly name: string }
  | { readonly kind: "saved"; readonly link: Link.Link }
  | { readonly kind: "rediscover"; readonly link: Link.Link };

const homeItems = computed<ReadonlyArray<HomeItem>>(() => [
  ...suggestions.value.map((item) => ({ kind: "recent" as const, query: item.query })),
  ...SearchHome.topics(links.value).map((topic) => ({ kind: "topic" as const, name: topic.name })),
  ...SearchHome.recentlySaved(links.value).map((link) => ({ kind: "saved" as const, link })),
  ...SearchHome.rediscover(links.value, DateTime.nowUnsafe()).map((link) => ({
    kind: "rediscover" as const,
    link,
  })),
]);
const indexOf = (kind: HomeItem["kind"], position: number): number =>
  homeItems.value.findIndex((item) => item.kind === kind) + position;
const titleOf = (link: Link.Link): string => link.title ?? LinkQuery.label(link.url);
const itemLabel = (item: HomeItem): string =>
  item.kind === "recent" ? item.query : item.kind === "topic" ? item.name : titleOf(item.link);

const state = computed(() => SearchRoute.fromQuery(onResults.value ? route.query : {}));
const chipsNow = computed(() =>
  SearchIntent.chips(
    {
      status: state.value.status,
      device: state.value.device,
      range: state.value.range,
      space: onResults.value ? String(route.query["space"] ?? "") : "",
      tag: onResults.value ? String(route.query["tag"] ?? "") : "",
    },
    known.value,
    i18n,
  ),
);

const typedLink = computed(() => LinkQuery.url(text.value));
const lookedUp = computed(() => LinkQuery.url(urlQ.value));
const lookup = useAtomValue(() => SearchAtoms.lookup(lookedUp.value));

const linkSuggestion = computed(() => {
  const url = typedLink.value;
  const answer = lookup.value;
  if (url === undefined || url !== lookedUp.value || answer === null) return undefined;
  if (!AsyncResult.isSuccess(answer)) return undefined;
  const link = answer.value;
  return link === null
    ? { kind: "save" as const, url, label: LinkQuery.label(url) }
    : { kind: "saved" as const, link, label: link.title ?? LinkQuery.label(url) };
});

const sections = computed(() =>
  [
    {
      kind: "topic" as const,
      title: i18n.t("search.topics"),
      icon: Hash,
      items: homeItems.value.filter((item) => item.kind === "topic"),
    },
    {
      kind: "saved" as const,
      title: i18n.t("search.recentlySaved"),
      icon: History,
      items: homeItems.value.filter((item) => item.kind === "saved"),
    },
    {
      kind: "rediscover" as const,
      title: i18n.t("search.rediscover"),
      icon: Sparkles,
      items: homeItems.value.filter((item) => item.kind === "rediscover"),
    },
  ].filter((section) => section.items.length > 0),
);

const focused = ref(false);
const showsHome = computed(() => text.value === "" && homeItems.value.length > 0);
const open = computed(
  () =>
    problem.value !== undefined ||
    (focused.value && (showsHome.value || linkSuggestion.value !== undefined)),
);
const active = ref(-1);
watch(open, () => (active.value = -1));

const listId = useId();
const optionId = (index: number) => `${listId}-option-${index}`;
const activeOption = computed(() => {
  if (!open.value) return undefined;
  if (linkSuggestion.value !== undefined) return optionId(0);
  return active.value === -1 ? undefined : optionId(active.value);
});

const pick = (query: string) => {
  text.value = query;
  remember(query);
  write(query);
};

const pickItem = (item: HomeItem, event?: Event) => {
  if (item.kind === "recent") return pick(item.query);
  blur(event);
  if (item.kind === "topic") {
    void router.push({ name: resultsRoute, query: { tag: item.name } });
  } else {
    void router.push({ name: "link-details", params: { id: item.link.id } });
  }
};

const applyIntent = (intent: SearchIntent.Intent): boolean => {
  if (SearchIntent.isEmpty(intent)) return false;
  const base = onResults.value ? route.query : {};
  const current = SearchRoute.fromQuery(base);
  const searching = intent.q.trim() !== "";
  const next: SearchRoute.State = {
    ...current,
    q: intent.q,
    status: intent.status === "" ? current.status : intent.status,
    device: intent.device === "" ? current.device : intent.device,
    range: intent.range === "" ? current.range : intent.range,
  };
  const feed = !searching && intent.status !== "" ? { feed: intent.status } : {};
  const query = {
    ...SearchRoute.withState(base, next),
    ...feed,
    ...(intent.space === "" ? {} : { space: intent.space }),
    ...(intent.tag === "" ? {} : { tag: intent.tag }),
  };
  text.value = intent.q;
  stopTimer();
  void router.push({ name: resultsRoute, query });
  return true;
};

const removeLastChip = (): boolean => {
  const last = chipsNow.value.at(-1);
  if (last === undefined) return false;
  const rest = Object.fromEntries(Object.entries(route.query).filter(([key]) => key !== last.kind));
  const query =
    last.kind === "space" || last.kind === "tag"
      ? rest
      : SearchRoute.withState(rest, { ...state.value, [last.kind]: "" });
  void router.replace({ name: resultsRoute, query });
  return true;
};

const blur = (event?: Event) => (event?.target as HTMLElement | null)?.blur?.();

const answerFor = (url: Link.Url): Promise<Link.Link | null> =>
  Effect.runPromise(
    AtomRegistry.getResult(registry, SearchAtoms.saved(url), { suspendOnWaiting: true }).pipe(
      Effect.orElseSucceed(() => null),
    ),
  );

let acting = false;

const actOnLink = async (url: Link.Url, event?: Event) => {
  if (acting) return;
  acting = true;
  try {
    flush();
    problem.value = undefined;
    const link = await answerFor(url);
    if (link !== null) {
      blur(event);
      await router.push({ name: "link-details", params: { id: link.id } });
      return;
    }
    text.value = "";
    write("");
    blur(event);
    const ok = await props.save(url);
    if (ok) return;
    if (text.value === "") text.value = url;
    problem.value = i18n.t("search.saveFailed");
  } finally {
    acting = false;
  }
};

const onKeydown = (event: KeyboardEvent) => {
  if (event.isComposing || event.altKey || event.metaKey || event.ctrlKey) return;
  if (event.key === "Escape") {
    event.preventDefault();
    text.value = "";
    problem.value = undefined;
    write("");
    blur(event);
  } else if (event.key === "Enter") {
    event.preventDefault();
    const link = typedLink.value;
    if (link !== undefined) return void actOnLink(link, event);
    const suggestion = open.value && showsHome.value ? homeItems.value[active.value] : undefined;
    if (suggestion !== undefined) return pickItem(suggestion, event);
    if (applyIntent(SearchIntent.parse(text.value, known.value))) {
      if (text.value.trim() !== "") remember(text.value);
      return blur(event);
    }
    flush();
    if (text.value.trim() !== "") remember(text.value);
    blur(event);
  } else if (event.key === "Backspace" && text.value === "" && removeLastChip()) {
    event.preventDefault();
  } else if (event.key === "ArrowDown" || event.key === "ArrowUp") {
    if (open.value && showsHome.value) {
      event.preventDefault();
      const step = event.key === "ArrowDown" ? 1 : -1;
      active.value = Math.max(-1, Math.min(homeItems.value.length - 1, active.value + step));
    } else if (event.key === "ArrowDown" && text.value.trim() !== "") {
      event.preventDefault();
      flush();
      blur(event);
    }
  }
};

const onFocus = () => (focused.value = true);
const onBlur = () => {
  focused.value = false;
  flush();
};
</script>

<template>
  <form role="search" data-slot="search-box" @submit.prevent>
    <FieldPopup
      :id="listId"
      :open="open"
      :label="i18n.t(linkSuggestion === undefined ? 'search.suggestions' : 'search.link')"
    >
      <SearchField
        :model-value="text"
        shortcut="⌘K"
        size="sm"
        v-bind="{
          role: 'combobox',
          'aria-label': i18n.t('search.field'),
          'aria-keyshortcuts': 'Meta+K Control+K /',
          'aria-autocomplete': 'list',
          'aria-expanded': open,
          'aria-controls': listId,
          'aria-activedescendant': activeOption,
          placeholder: i18n.t('search.placeholder'),
          autocomplete: 'off',
          enterkeyhint: linkSuggestion?.kind === 'save' ? 'done' : 'search',
          onKeydown,
          onFocus,
          onBlur,
        }"
        @update:model-value="onInput"
      />
      <template #panel>
        <FieldPopupItem
          v-if="linkSuggestion?.kind === 'save'"
          :id="optionId(0)"
          active
          :label="i18n.t('search.saveLink', { site: linkSuggestion.label })"
          v-bind="{ 'data-link': 'save' }"
          @pick="actOnLink(linkSuggestion.url)"
        >
          <template #icon><Plus aria-hidden="true" /></template>
          {{ i18n.t("search.save", { site: linkSuggestion.label }) }}
          <template #note><Kbd>↵</Kbd></template>
        </FieldPopupItem>
        <FieldPopupItem
          v-else-if="linkSuggestion?.kind === 'saved'"
          :id="optionId(0)"
          active
          :label="i18n.t('search.alreadySavedLabel', { title: linkSuggestion.label })"
          v-bind="{ 'data-link': 'saved' }"
          @pick="actOnLink(linkSuggestion.link.url)"
        >
          <template #icon><Check aria-hidden="true" /></template>
          {{ linkSuggestion.label }}
          <template #note>{{ i18n.t("search.alreadySaved") }}</template>
        </FieldPopupItem>
        <template v-else-if="showsHome && focused">
          <FieldPopupHeading v-if="suggestions.length > 0">{{
            i18n.t("search.recent")
          }}</FieldPopupHeading>
          <FieldPopupItem
            v-for="(item, index) in suggestions"
            :id="optionId(index)"
            :key="item.query"
            :active="index === active"
            v-bind="{ 'data-recent': item.query }"
            @pick="pick(item.query)"
          >
            <template #icon><Clock aria-hidden="true" /></template>
            {{ item.query }}
            <template #trailing>
              <Button as-child variant="ghost" size="sm">
                <button
                  type="button"
                  tabindex="-1"
                  data-action="forget"
                  :aria-label="i18n.t('search.forget', { query: item.query })"
                  :title="i18n.t('search.forgetTitle')"
                  @click="forget(item.query)"
                >
                  <X aria-hidden="true" />
                </button>
              </Button>
            </template>
          </FieldPopupItem>
          <template v-for="section in sections" :key="section.kind">
            <FieldPopupHeading>
              {{ section.title }}
            </FieldPopupHeading>
            <FieldPopupItem
              v-for="(item, position) in section.items"
              :id="optionId(indexOf(section.kind, position))"
              :key="section.kind + position"
              :active="indexOf(section.kind, position) === active"
              v-bind="{ [`data-${section.kind}`]: '' }"
              @pick="pickItem(item)"
            >
              <template #icon><component :is="section.icon" aria-hidden="true" /></template>
              {{ itemLabel(item) }}
            </FieldPopupItem>
          </template>
        </template>
      </template>
      <template v-if="problem !== undefined" #alert>{{ problem }}</template>
    </FieldPopup>
  </form>
</template>

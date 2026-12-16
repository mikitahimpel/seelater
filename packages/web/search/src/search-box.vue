<script setup lang="ts">
import { injectRegistry, useAtomSet, useAtomValue } from "@effect/atom-vue";
import { Check, Clock, Plus, X } from "@lucide/vue";
import type * as Link from "@seelater/contracts-domain/link";
import Button from "@seelater/web-ui/button";
import FieldPopup from "@seelater/web-ui/field-popup";
import FieldPopupItem from "@seelater/web-ui/field-popup-item";
import Kbd from "@seelater/web-ui/kbd";
import SearchField from "@seelater/web-ui/search-field";
import * as Effect from "effect/Effect";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import * as AtomRegistry from "effect/reactivity/AtomRegistry";
import { computed, onBeforeUnmount, ref, useId, watch } from "vue";
import { useRoute, useRouter } from "vue-router";
import * as LinkQuery from "./link-query.ts";
import * as SearchAtoms from "./search-atoms.ts";
import * as SearchRoute from "./search-route.ts";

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

const focused = ref(false);
const showsRecent = computed(() => text.value === "" && suggestions.value.length > 0);
const open = computed(
  () =>
    problem.value !== undefined ||
    (focused.value && (showsRecent.value || linkSuggestion.value !== undefined)),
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
    problem.value = "Couldn't save that link. Try again.";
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
    const suggestion =
      open.value && showsRecent.value ? suggestions.value[active.value] : undefined;
    if (suggestion !== undefined) return pick(suggestion.query);
    flush();
    if (text.value.trim() !== "") remember(text.value);
    blur(event);
  } else if (event.key === "ArrowDown" || event.key === "ArrowUp") {
    if (open.value && showsRecent.value) {
      event.preventDefault();
      const step = event.key === "ArrowDown" ? 1 : -1;
      active.value = Math.max(-1, Math.min(suggestions.value.length - 1, active.value + step));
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
      :label="linkSuggestion === undefined ? 'Recent searches' : 'Link'"
    >
      <SearchField
        :model-value="text"
        shortcut="⌘K"
        size="sm"
        v-bind="{
          role: 'combobox',
          'aria-label': 'Search or save a link',
          'aria-keyshortcuts': 'Meta+K Control+K /',
          'aria-autocomplete': 'list',
          'aria-expanded': open,
          'aria-controls': listId,
          'aria-activedescendant': activeOption,
          placeholder: 'Search or paste a link',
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
          :label="`Save link ${linkSuggestion.label}`"
          v-bind="{ 'data-link': 'save' }"
          @pick="actOnLink(linkSuggestion.url)"
        >
          <template #icon><Plus aria-hidden="true" /></template>
          Save {{ linkSuggestion.label }}
          <template #note><Kbd>↵</Kbd></template>
        </FieldPopupItem>
        <FieldPopupItem
          v-else-if="linkSuggestion?.kind === 'saved'"
          :id="optionId(0)"
          active
          :label="`Already saved: ${linkSuggestion.label}`"
          v-bind="{ 'data-link': 'saved' }"
          @pick="actOnLink(linkSuggestion.link.url)"
        >
          <template #icon><Check aria-hidden="true" /></template>
          {{ linkSuggestion.label }}
          <template #note>Already saved</template>
        </FieldPopupItem>
        <template v-else-if="showsRecent && focused">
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
                  :aria-label="`Remove ${item.query} from recent searches`"
                  title="Remove"
                  @click="forget(item.query)"
                >
                  <X aria-hidden="true" />
                </button>
              </Button>
            </template>
          </FieldPopupItem>
        </template>
      </template>
      <template v-if="problem !== undefined" #alert>{{ problem }}</template>
    </FieldPopup>
  </form>
</template>

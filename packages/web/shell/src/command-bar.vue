<script setup lang="ts">
import { injectRegistry, useAtomSet, useAtomValue } from "@effect/atom-vue";
import {
  Clock,
  ArrowRight,
  Copy,
  FileText,
  Plus,
  Search,
  Settings as SettingsIcon,
} from "@lucide/vue";
import { useI18n } from "@seelater/web-i18n/i18n";
import * as ConnectAtoms from "@seelater/web-connect/connect-atoms";
import * as LinksAtoms from "@seelater/web-links/links-atoms";
import { useSaveTypedLink } from "@seelater/web-links/save-typed-link";
import * as LinkQuery from "@seelater/web-search/link-query";
import * as SearchAtoms from "@seelater/web-search/search-atoms";
import CommandPalette from "@seelater/web-ui/command-palette";
import FieldPopupHeading from "@seelater/web-ui/field-popup-heading";
import FieldPopupItem from "@seelater/web-ui/field-popup-item";
import Input from "@seelater/web-ui/input";
import Kbd from "@seelater/web-ui/kbd";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import { computed, nextTick, ref, useId, watch } from "vue";
import { useRouter } from "vue-router";
import * as AppShortcuts from "./app-shortcuts.ts";
import * as CommandItems from "./command-items.ts";

const registry = injectRegistry();
const router = useRouter();
const saveTypedLink = useSaveTypedLink();
const i18n = useI18n();

const open = useAtomValue(() => AppShortcuts.commandBar);
const setOpen = (value: boolean) => registry.set(AppShortcuts.commandBar, value);

const text = ref("");
const active = ref(-1);
const field = ref<{ $el?: HTMLElement } | null>(null);

const recent = useAtomValue(() => SearchAtoms.recent);
const remember = useAtomSet(() => SearchAtoms.remember);
const copy = useAtomSet(() => LinksAtoms.copy);
const info = useAtomValue(() => ConnectAtoms.info);
const connector = computed(() =>
  AsyncResult.isSuccess(info.value) && typeof info.value.value.mcpUrl === "string"
    ? info.value.value.mcpUrl
    : undefined,
);

const query = computed(() =>
  CommandItems.searchable(text.value)
    ? { q: text.value.trim(), mode: "hybrid" as const }
    : undefined,
);
const found = useAtomValue(() => SearchAtoms.results(query.value));
const links = computed(() => {
  const answer = found.value;
  return answer !== null && AsyncResult.isSuccess(answer)
    ? answer.value.hits.map((hit) => hit.link)
    : [];
});

const typedLink = computed(() => LinkQuery.url(text.value));
const items = computed(() =>
  CommandItems.build({
    text: text.value,
    savable:
      typedLink.value === undefined
        ? undefined
        : { url: typedLink.value, label: LinkQuery.label(typedLink.value) },
    links: links.value,
    recents: AsyncResult.isSuccess(recent.value)
      ? recent.value.value.map((item) => item.query)
      : [],
    connector: connector.value !== undefined,
    translator: i18n,
  }),
);

const sections = computed(() => {
  const grouped: Array<{
    title: string;
    entries: Array<{ item: CommandItems.Item; index: number }>;
  }> = [];
  items.value.forEach((item, index) => {
    const title = i18n.t(CommandItems.sectionOf(item));
    const last = grouped.at(-1);
    if (last !== undefined && last.title === title) last.entries.push({ item, index });
    else grouped.push({ title, entries: [{ item, index }] });
  });
  return grouped;
});

const listId = useId();
const optionId = (index: number) => `${listId}-${index}`;

watch(open, (now) => {
  if (!now) return;
  text.value = "";
  active.value = -1;
  void nextTick(() => field.value?.$el?.querySelector("input")?.focus());
});
watch(items, () => (active.value = items.value.length > 0 ? 0 : -1));

const labelOf = (item: CommandItems.Item): string =>
  item.kind === "save"
    ? i18n.t("shell.command.save", { site: item.label })
    : item.kind === "search"
      ? i18n.t("shell.command.searchFor", { query: item.query })
      : item.kind === "link"
        ? (item.link.title ?? LinkQuery.label(item.link.url))
        : item.kind === "action"
          ? i18n.t(item.action.label)
          : item.query;

const iconOf = (item: CommandItems.Item) =>
  item.kind === "save"
    ? Plus
    : item.kind === "search"
      ? Search
      : item.kind === "link"
        ? FileText
        : item.kind === "recent"
          ? Clock
          : item.action.id === "copy-connector"
            ? Copy
            : item.action.id === "settings"
              ? SettingsIcon
              : ArrowRight;

const routeNames = { inbox: "links", "open-now": "open-tabs", settings: "settings" } as const;

const run = async (item: CommandItems.Item) => {
  setOpen(false);
  if (item.kind === "save") {
    await saveTypedLink(item.url);
    await router.push({ name: "links" });
  } else if (item.kind === "search" || item.kind === "recent") {
    remember(item.query);
    await router.push({ name: "links", query: { q: item.query } });
  } else if (item.kind === "link") {
    await router.push({ name: "link-details", params: { id: item.link.id } });
  } else if (item.action.id === "copy-connector") {
    if (connector.value !== undefined) copy(connector.value);
  } else {
    await router.push({ name: routeNames[item.action.id] });
  }
};

const onKeydown = (event: KeyboardEvent) => {
  if (event.isComposing) return;
  if (event.key === "ArrowDown" || event.key === "ArrowUp") {
    event.preventDefault();
    active.value = CommandItems.step(
      active.value,
      items.value.length,
      event.key === "ArrowDown" ? 1 : -1,
    );
  } else if (event.key === "Enter") {
    event.preventDefault();
    const item = items.value[active.value];
    if (item !== undefined) void run(item);
  }
};
</script>

<template>
  <CommandPalette :open="open" :label="i18n.t('shell.command.label')" @update:open="setOpen">
    <template #input>
      <Input
        ref="field"
        :model-value="text"
        v-bind="{
          role: 'combobox',
          'aria-label': i18n.t('shell.command.field'),
          'aria-controls': listId,
          'aria-expanded': true,
          'aria-activedescendant': active < 0 ? undefined : optionId(active),
          placeholder: i18n.t('shell.command.placeholder'),
          autocomplete: 'off',
          'data-slot': 'command-input',
          onKeydown,
        }"
        @update:model-value="text = String($event ?? '')"
      />
    </template>
    <ul
      :id="listId"
      role="listbox"
      :aria-label="i18n.t('shell.command.results')"
      class="flex flex-col"
      data-slot="command-list"
    >
      <template v-for="section in sections" :key="section.title">
        <FieldPopupHeading>
          {{ section.title }}
        </FieldPopupHeading>
        <FieldPopupItem
          v-for="entry in section.entries"
          :id="optionId(entry.index)"
          :key="entry.index"
          :active="entry.index === active"
          v-bind="{ 'data-command': entry.item.kind }"
          @pick="run(entry.item)"
        >
          <template #icon><component :is="iconOf(entry.item)" aria-hidden="true" /></template>
          {{ labelOf(entry.item) }}
          <template v-if="entry.index === active" #note><Kbd>↵</Kbd></template>
        </FieldPopupItem>
      </template>
      <FieldPopupHeading v-if="items.length === 0">
        {{ i18n.t(text.trim() === "" ? "shell.command.empty" : "shell.command.noMatches") }}
      </FieldPopupHeading>
    </ul>
  </CommandPalette>
</template>

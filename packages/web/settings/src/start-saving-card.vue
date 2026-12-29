<script setup lang="ts">
import type * as Catalogs from "@seelater/web-i18n/catalogs";
import { useI18n } from "@seelater/web-i18n/i18n";
import Button from "@seelater/web-ui/button";
import Card from "@seelater/web-ui/card";
import CardHeader from "@seelater/web-ui/card-header";
import CardTitle from "@seelater/web-ui/card-title";
import ListRow from "@seelater/web-ui/list-row";
import ListRowTitle from "@seelater/web-ui/list-row-title";
import { computed } from "vue";
import { RouterLink } from "vue-router";

const i18n = useI18n();

const props = defineProps<{
  scenario: "links" | "tabs";
}>();

interface Option {
  readonly id: string;
  // A product name, or a message from the catalog.
  readonly title: Catalogs.MessageKey | "iPhone" | "Claude";
  readonly description: Catalogs.MessageKey;
  readonly action: Catalogs.MessageKey;
  readonly guide: "iphone" | "extension" | "mac" | "claude";
}

const cards: Readonly<
  Record<typeof props.scenario, { title: Catalogs.MessageKey; options: ReadonlyArray<Option> }>
> = {
  links: {
    title: "settings.start.links.title",
    options: [
      {
        id: "zen",
        title: "settings.start.zen.title",
        description: "settings.start.zen.save",
        action: "settings.start.setUp",
        guide: "extension",
      },
      {
        id: "iphone",
        title: "iPhone",
        description: "settings.start.iphone.save",
        action: "settings.start.setUp",
        guide: "iphone",
      },
      {
        id: "claude",
        title: "Claude",
        description: "settings.start.claude.save",
        action: "settings.start.setUp",
        guide: "claude",
      },
    ],
  },
  tabs: {
    title: "settings.start.tabs.title",
    options: [
      {
        id: "zen",
        title: "settings.start.zen.title",
        description: "settings.start.zen.tabs",
        action: "settings.start.addZen",
        guide: "extension",
      },
      {
        id: "iphone",
        title: "iPhone",
        description: "settings.start.iphone.tabs",
        action: "settings.start.addMac",
        guide: "mac",
      },
    ],
  },
};

const card = computed(() => cards[props.scenario]);
const words = (text: Option["title"]): string =>
  text === "iPhone" || text === "Claude" ? text : i18n.t(text);
</script>

<template>
  <Card data-slot="start-saving" v-bind="{ 'aria-label': i18n.t(card.title), role: 'region' }">
    <CardHeader>
      <CardTitle as="h2">{{ i18n.t(card.title) }}</CardTitle>
    </CardHeader>
    <ul>
      <ListRow v-for="option in card.options" :key="option.id" as="li" :data-option="option.id">
        <template #title>
          <ListRowTitle>{{ words(option.title) }}</ListRowTitle>
        </template>
        <template #meta>
          <span>{{ i18n.t(option.description) }}</span>
        </template>
        <template #trailing>
          <Button as-child variant="secondary" size="sm">
            <RouterLink :to="{ name: 'settings-devices', query: { guide: option.guide } }">
              {{ i18n.t(option.action) }}
            </RouterLink>
          </Button>
        </template>
      </ListRow>
    </ul>
  </Card>
</template>

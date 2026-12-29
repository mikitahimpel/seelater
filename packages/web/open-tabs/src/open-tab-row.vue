<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import { ArrowUpRight, Bookmark, BookmarkCheck, Copy, Ellipsis } from "@lucide/vue";
import Badge from "@seelater/web-ui/badge";
import Button from "@seelater/web-ui/button";
import CheckToggle from "@seelater/web-ui/check-toggle";
import CompactRow from "@seelater/web-ui/compact-row";
import CompactRowThumb from "@seelater/web-ui/compact-row-thumb";
import CompactRowTitle from "@seelater/web-ui/compact-row-title";
import DropdownMenu from "@seelater/web-ui/dropdown-menu";
import DropdownMenuContent from "@seelater/web-ui/dropdown-menu-content";
import DropdownMenuItem from "@seelater/web-ui/dropdown-menu-item";
import DropdownMenuTrigger from "@seelater/web-ui/dropdown-menu-trigger";
import Kbd from "@seelater/web-ui/kbd";
import SiteIcon from "@seelater/web-ui/site-icon";
import * as SiteTitle from "@seelater/web-ui/site-title";
import { computed, useTemplateRef } from "vue";
import { RouterLink } from "vue-router";
import type * as OpenTabsView from "./open-tabs-view.ts";

const i18n = useI18n();

const props = defineProps<{
  tab: OpenTabsView.TabRow;
  selected: boolean;
  revealed: boolean;
  picking: boolean;
  picked: boolean;
  showDevice: boolean;
  leaving?: boolean;
}>();
const emit = defineEmits<{
  select: [];
  reveal: [revealed: boolean];
  hold: [];
  pick: [];
  save: [];
  copy: [];
  done: [];
  close: [];
}>();

const link = useTemplateRef<HTMLAnchorElement>("link");
const focus = () => link.value?.focus();
defineExpose({ focus });

const title = computed(() =>
  props.tab.title === null ? props.tab.url : SiteTitle.strip(props.tab.title, props.tab.url),
);

const onRowClick = () => (props.picking ? emit("pick") : emit("select"));
const onTitleClick = (event: MouseEvent) => {
  if (props.picking) event.preventDefault();
};
</script>

<template>
  <CompactRow
    as="li"
    :selected="selected"
    :revealed="revealed"
    :leaving="leaving"
    :data-tab="tab.key"
    :data-saved="tab.saved === null ? undefined : ''"
    v-bind="{ onClick: onRowClick }"
    @update:revealed="(next) => emit('reveal', next)"
    @hold="emit('hold')"
  >
    <template #leading>
      <CheckToggle
        v-if="picking"
        :checked="picked"
        :label="i18n.t('tabs.row.select', { title })"
        @update:checked="emit('pick')"
      />
      <SiteIcon v-else :url="tab.url" />
    </template>
    <template #title>
      <CompactRowTitle as-child>
        <a
          ref="link"
          :href="tab.url"
          target="_blank"
          rel="noopener noreferrer"
          :title="tab.url"
          data-slot="open-tab-title"
          @focus="emit('select')"
          @click="onTitleClick"
          >{{ title }}</a
        >
      </CompactRowTitle>
    </template>
    <template #meta>
      <span data-slot="open-tab-host">{{ tab.host }}</span>
      <span v-if="showDevice" data-shrink="">{{ tab.deviceName }}</span>
      <span v-if="tab.age.label !== null" data-slot="open-tab-age" class="tabular-nums">{{
        tab.age.label
      }}</span>
      <span v-if="tab.active !== null" data-slot="open-tab-active" class="tabular-nums">{{
        tab.active
      }}</span>
    </template>
    <template v-if="tab.saved !== null" #trailing>
      <CompactRowThumb
        v-if="tab.saved.imageUrl !== null"
        :src="tab.saved.imageUrl"
        class="max-sm:hidden"
      />
      <Badge as-child variant="outline">
        <RouterLink
          :to="{ name: 'link-details', params: { id: tab.saved.id } }"
          data-slot="open-tab-saved"
          :title="i18n.t('tabs.row.savedTitle')"
          v-bind="{ onClick: (event: MouseEvent) => event.stopPropagation() }"
        >
          <BookmarkCheck aria-hidden="true" />{{ i18n.t("tabs.row.saved") }}
        </RouterLink>
      </Badge>
    </template>
    <template v-if="!picking" #actions>
      <Button v-if="tab.saved === null" as-child variant="ghost" size="sm">
        <button
          type="button"
          data-action="save"
          :aria-label="i18n.t('tabs.saveToSeeLater')"
          :title="i18n.t('tabs.saveToSeeLater')"
          @click.stop="emit('save')"
        >
          <Bookmark aria-hidden="true" /><span class="max-sm:hidden">{{
            i18n.t("tabs.row.save")
          }}</span>
          <Kbd class="max-sm:hidden">S</Kbd>
        </button>
      </Button>
      <Button as-child variant="ghost" size="icon-sm">
        <button
          type="button"
          data-action="copy"
          :aria-label="i18n.t('tabs.row.copy')"
          :title="i18n.t('tabs.row.copy')"
          @click.stop="emit('copy')"
        >
          <Copy aria-hidden="true" />
        </button>
      </Button>
      <Button as-child variant="ghost" size="icon-sm">
        <a
          :href="tab.url"
          target="_blank"
          rel="noopener noreferrer"
          data-action="open"
          :aria-label="i18n.t('tabs.row.openHere')"
          :title="i18n.t('tabs.row.openHere')"
          v-bind="{ onClick: (event: MouseEvent) => event.stopPropagation() }"
        >
          <ArrowUpRight aria-hidden="true" />
        </a>
      </Button>
      <DropdownMenu @update:open="(open: boolean) => open && emit('select')">
        <DropdownMenuTrigger as-child>
          <Button as-child variant="ghost" size="icon-sm">
            <button
              type="button"
              data-action="more"
              :aria-label="i18n.t('tabs.row.more')"
              :title="i18n.t('tabs.row.more')"
              v-bind="{ onClick: (event: MouseEvent) => event.stopPropagation() }"
            >
              <Ellipsis aria-hidden="true" />
            </button>
          </Button>
        </DropdownMenuTrigger>
        <DropdownMenuContent align="end">
          <DropdownMenuItem data-action="done" :disabled="tab.silent" @select="emit('done')">
            <span class="flex-1">{{
              i18n.t(tab.controlled ? "tabs.row.doneAndClose" : "tabs.row.done")
            }}</span
            ><Kbd>E</Kbd>
          </DropdownMenuItem>
          <DropdownMenuItem
            v-if="tab.controlled"
            data-action="close"
            :disabled="tab.silent"
            @select="emit('close')"
          >
            <span class="flex-1">{{ i18n.t("tabs.row.closeOn", { device: tab.deviceName }) }}</span
            ><Kbd>W</Kbd>
          </DropdownMenuItem>
        </DropdownMenuContent>
      </DropdownMenu>
    </template>
  </CompactRow>
</template>

<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import type * as SearchGroup from "@seelater/contracts-api/search";
import type * as Link from "@seelater/contracts-domain/link";
import FilterMenu from "@seelater/web-ui/filter-menu";
import ScrollRow from "@seelater/web-ui/scroll-row";
import type { SegmentedControlOption } from "@seelater/web-ui/segmented-control-option";
import ToggleChip from "@seelater/web-ui/toggle-chip";
import { computed } from "vue";
import * as SearchRequest from "./search-request.ts";
import * as SearchIntent from "./search-intent.ts";

const i18n = useI18n();

const props = defineProps<{
  form: SearchRequest.Form;
  count: number | undefined;
  waiting: boolean;
  devices: ReadonlyArray<SegmentedControlOption<string>>;
}>();
const emit = defineEmits<{ change: [form: SearchRequest.Form] }>();

const update = (patch: Partial<SearchRequest.Form>) => emit("change", { ...props.form, ...patch });

const types = computed(() =>
  SearchRequest.types.map((value) => ({ value, label: i18n.t(SearchRequest.typeLabels[value]) })),
);
const modes = computed(() =>
  SearchRequest.modes.map((mode) => ({ value: mode.value, label: i18n.t(mode.label) })),
);
const ranges = computed(() =>
  SearchRequest.ranges.map((range) => ({ value: range.value, label: i18n.t(range.label) })),
);

const summary = computed(() => {
  const query = props.form.q.trim();
  return props.count === undefined
    ? i18n.t("search.searching", { query })
    : i18n.t("search.results", { count: props.count, query });
});
</script>

<template>
  <div
    class="flex flex-col gap-2 sm:flex-row sm:flex-wrap sm:items-center"
    data-slot="search-bar"
    :aria-busy="waiting || undefined"
  >
    <div class="flex min-w-0 items-center gap-2">
      <p class="flex min-w-0 items-center gap-2 text-body text-muted-foreground">
        <span class="truncate" data-slot="search-summary" role="status">{{ summary }}</span>
        <span aria-hidden="true">·</span>
      </p>
      <FilterMenu
        plain
        :label="i18n.t('search.mode')"
        :options="modes"
        :model-value="form.mode"
        @update:model-value="(mode) => update({ mode: mode === '' ? 'hybrid' : mode })"
      />
    </div>
    <ScrollRow
      class="sm:ml-auto"
      v-bind="{ role: 'group', 'aria-label': i18n.t('search.filters') }"
    >
      <FilterMenu
        :label="i18n.t('search.type')"
        :options="types"
        :model-value="form.type"
        @update:model-value="(type: Link.LinkType | '') => update({ type })"
      />
      <FilterMenu
        v-if="devices.length > 0"
        :label="i18n.t('search.device')"
        :options="devices"
        :model-value="form.device"
        @update:model-value="(device) => update({ device })"
      />
      <FilterMenu
        :label="i18n.t('search.date')"
        :options="ranges"
        :model-value="form.range"
        @update:model-value="(range: SearchRequest.Range | '') => update({ range })"
      />
      <ToggleChip
        v-if="form.status !== ''"
        pressed
        data-clear="status"
        @update:pressed="update({ status: '' })"
      >
        {{ i18n.t(SearchIntent.statusLabels[form.status]) }}
        <span class="sr-only">{{ i18n.t("search.clearStatus") }}</span>
      </ToggleChip>
      <ToggleChip
        v-if="form.tag !== ''"
        pressed
        data-clear="tag"
        @update:pressed="update({ tag: '' })"
      >
        {{ form.tag }}
        <span class="sr-only">{{ i18n.t("search.clearTag") }}</span>
      </ToggleChip>
      <ToggleChip
        v-if="form.space !== ''"
        pressed
        data-clear="space"
        @update:pressed="update({ space: '' })"
      >
        {{ form.space }}
        <span class="sr-only">{{ i18n.t("search.clearSpace") }}</span>
      </ToggleChip>
    </ScrollRow>
  </div>
</template>

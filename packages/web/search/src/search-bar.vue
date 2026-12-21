<script setup lang="ts">
import type * as SearchGroup from "@seelater/contracts-api/search";
import type * as Link from "@seelater/contracts-domain/link";
import FilterMenu from "@seelater/web-ui/filter-menu";
import ScrollRow from "@seelater/web-ui/scroll-row";
import type { SegmentedControlOption } from "@seelater/web-ui/segmented-control-option";
import ToggleChip from "@seelater/web-ui/toggle-chip";
import { computed } from "vue";
import * as SearchRequest from "./search-request.ts";

const props = defineProps<{
  form: SearchRequest.Form;
  count: number | undefined;
  waiting: boolean;
  devices: ReadonlyArray<SegmentedControlOption<string>>;
}>();
const emit = defineEmits<{ change: [form: SearchRequest.Form] }>();

const update = (patch: Partial<SearchRequest.Form>) => emit("change", { ...props.form, ...patch });

const types = SearchRequest.types.map((value) => ({
  value,
  label: SearchRequest.typeLabels[value],
}));

const summary = computed(() => {
  const query = props.form.q.trim();
  if (props.count === undefined) return `Searching for “${query}”`;
  return `${props.count} ${props.count === 1 ? "result" : "results"} for “${query}”`;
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
        label="Search mode"
        :options="SearchRequest.modes"
        :model-value="form.mode"
        @update:model-value="(mode) => update({ mode: mode === '' ? 'hybrid' : mode })"
      />
    </div>
    <ScrollRow class="sm:ml-auto" v-bind="{ role: 'group', 'aria-label': 'Filters' }">
      <FilterMenu
        label="Type"
        :options="types"
        :model-value="form.type"
        @update:model-value="(type: Link.LinkType | '') => update({ type })"
      />
      <FilterMenu
        v-if="devices.length > 0"
        label="Device"
        :options="devices"
        :model-value="form.device"
        @update:model-value="(device) => update({ device })"
      />
      <FilterMenu
        label="Date"
        :options="SearchRequest.ranges"
        :model-value="form.range"
        @update:model-value="(range: SearchRequest.Range | '') => update({ range })"
      />
      <ToggleChip
        v-if="form.status !== ''"
        pressed
        data-clear="status"
        @update:pressed="update({ status: '' })"
      >
        {{ form.status === "new" ? "New" : form.status === "seen" ? "Seen" : "Done" }}
        <span class="sr-only">(clear status filter)</span>
      </ToggleChip>
      <ToggleChip
        v-if="form.tag !== ''"
        pressed
        data-clear="tag"
        @update:pressed="update({ tag: '' })"
      >
        #{{ form.tag }}
        <span class="sr-only">(clear tag filter)</span>
      </ToggleChip>
      <ToggleChip
        v-if="form.space !== ''"
        pressed
        data-clear="space"
        @update:pressed="update({ space: '' })"
      >
        {{ form.space }}
        <span class="sr-only">(clear space filter)</span>
      </ToggleChip>
    </ScrollRow>
  </div>
</template>

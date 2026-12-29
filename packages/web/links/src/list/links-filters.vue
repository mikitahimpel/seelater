<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import * as AtomVue from "@effect/atom-vue";
import * as Link from "@seelater/contracts-domain/link";
import type * as Space from "@seelater/contracts-domain/space";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import { computed } from "vue";
import FilterMenu from "@seelater/web-ui/filter-menu";
import SegmentedControl from "@seelater/web-ui/segmented-control";
import type { SegmentedControlOption } from "@seelater/web-ui/segmented-control-option";
import ToggleChip from "@seelater/web-ui/toggle-chip";
import * as LinkDisplay from "../link-display.ts";
import * as LinksAtoms from "../links-atoms.ts";

const i18n = useI18n();

const props = defineProps<{ filters: LinksAtoms.Filters }>();
const emit = defineEmits<{ change: [filters: LinksAtoms.Filters] }>();

const update = (patch: Partial<LinksAtoms.Filters>) =>
  emit("change", { ...props.filters, ...patch });

const feeds = computed((): ReadonlyArray<SegmentedControlOption<LinksAtoms.Feed>> => [
  { value: "inbox", label: i18n.t("links.feed.inbox") },
  { value: "new", label: i18n.t("links.feed.new") },
  { value: "seen", label: i18n.t("links.feed.seen") },
  { value: "done", label: i18n.t("links.feed.done") },
]);

const types = computed(() =>
  Link.LinkType.literals.map((value) => ({
    value,
    label: i18n.t(LinkDisplay.typeLabels[value]),
  })),
);

const spacesResult = AtomVue.useAtomValue(() => LinksAtoms.spaces);
const spaces = computed(() => {
  const known = AsyncResult.isSuccess(spacesResult.value)
    ? spacesResult.value.value.spaces.map((space) => space.name)
    : [];
  const chosen = props.filters.space;
  const listed = known.find((name) => name.toLowerCase() === chosen?.toLowerCase());
  const names = chosen === undefined || listed !== undefined ? known : [...known, chosen];
  return { names, chosen: listed ?? chosen ?? "" };
});
const spaceOptions = computed(() =>
  spaces.value.names.map((name) => ({ value: name, label: name })),
);
</script>

<template>
  <div class="flex flex-wrap items-center gap-2">
    <SegmentedControl
      :label="i18n.t('links.feed.label')"
      size="sm"
      :options="feeds"
      :model-value="filters.feed"
      @update:model-value="(feed) => update({ feed })"
    />
    <div
      class="flex flex-wrap items-center gap-2 max-sm:w-full"
      role="group"
      :aria-label="i18n.t('links.filters.label')"
    >
      <FilterMenu
        :label="i18n.t('links.filters.type')"
        :options="types"
        :model-value="filters.type ?? ''"
        @update:model-value="(type) => update({ type: type === '' ? undefined : type })"
      />
      <FilterMenu
        v-if="spaceOptions.length > 0"
        :label="i18n.t('links.filters.space')"
        data-filter-menu="space"
        :options="spaceOptions"
        :model-value="spaces.chosen"
        @update:model-value="
          (space) => update({ space: space === '' ? undefined : (space as Space.SpaceName) })
        "
      />
      <ToggleChip
        v-if="filters.tag !== undefined"
        pressed
        data-clear="tag"
        @update:pressed="update({ tag: undefined })"
      >
        #{{ filters.tag }}
        <span class="sr-only">{{ i18n.t("links.filters.clearTag") }}</span>
      </ToggleChip>
    </div>
  </div>
</template>

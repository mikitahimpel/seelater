<script setup lang="ts">
import { computed } from "vue";
import Skeleton from "../skeleton/skeleton.vue";
import StatusDot from "../status-dot/status-dot.vue";
import ListRow from "./list-row.vue";

const props = withDefaults(
  defineProps<{ as?: string; leading?: boolean; trailing?: boolean; index?: number }>(),
  { as: "div", leading: false, trailing: false, index: 0 },
);

const titleWidths = ["w-40", "w-52", "w-36", "w-48"] as const;
const metaWidths = ["w-32", "w-24", "w-40"] as const;
const titleWidth = computed(() => titleWidths[props.index % titleWidths.length]);
const metaWidth = computed(() => metaWidths[props.index % metaWidths.length]);
</script>

<template>
  <ListRow :as="as" data-skeleton="" class="pointer-events-none" v-bind="{ 'aria-hidden': 'true' }">
    <template v-if="leading" #leading><StatusDot tone="muted" /></template>
    <template #title>
      <div class="flex h-control-md min-w-0 items-center sm:flex-1">
        <Skeleton lane="title" :class="titleWidth" />
      </div>
    </template>
    <template #meta><Skeleton lane="meta" :class="metaWidth" /></template>
    <slot />
    <template v-if="trailing" #trailing><Skeleton shape="chip" /></template>
  </ListRow>
</template>

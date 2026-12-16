<script setup lang="ts">
import Skeleton from "../skeleton/skeleton.vue";
import MediaRow from "./media-row.vue";

withDefaults(defineProps<{ as?: string; tags?: boolean }>(), { as: "div", tags: false });
</script>

<template>
  <MediaRow
    :as="as"
    data-skeleton=""
    class="pointer-events-none"
    v-bind="{ 'aria-hidden': 'true' }"
  >
    <template #thumb><Skeleton shape="thumb" /></template>
    <template #title><Skeleton class="w-3/5" /></template>
    <template #meta><Skeleton class="w-2/5" /></template>
    <template #summary><Skeleton class="w-4/5" /></template>
    <template v-if="tags" #tags>
      <div class="flex gap-1"><Skeleton shape="tag" /><Skeleton shape="tag" /></div>
    </template>
  </MediaRow>
</template>

<script setup lang="ts">
import Skeleton from "../skeleton/skeleton.vue";
import MediaRow from "./media-row.vue";

withDefaults(defineProps<{ as?: string; tags?: boolean; index?: number }>(), {
  as: "div",
  tags: false,
  index: 0,
});
</script>

<template>
  <MediaRow
    :as="as"
    data-skeleton=""
    class="pointer-events-none"
    v-bind="{ 'aria-hidden': 'true' }"
  >
    <template #thumb><Skeleton shape="thumb" /></template>
    <template #title><Skeleton lane="title" :index="index" /></template>
    <template #meta><Skeleton lane="meta" :index="index" /></template>
    <template #summary><Skeleton lane="summary" :index="index" /></template>
    <template v-if="tags" #tags>
      <div class="flex gap-1"><Skeleton shape="tag" /><Skeleton shape="tag" /></div>
    </template>
  </MediaRow>
</template>

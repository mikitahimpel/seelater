<script setup lang="ts">
import Skeleton from "../skeleton/skeleton.vue";
import CompactRow from "./compact-row.vue";

withDefaults(defineProps<{ as?: string; index?: number }>(), { as: "div", index: 0 });
</script>

<template>
  <CompactRow
    :as="as"
    data-skeleton=""
    class="pointer-events-none"
    v-bind="{ 'aria-hidden': 'true' }"
  >
    <template #leading><Skeleton shape="icon" /></template>
    <template #title><Skeleton lane="title" :index="index" /></template>
    <template #meta><Skeleton lane="meta" :index="index" /></template>
  </CompactRow>
</template>

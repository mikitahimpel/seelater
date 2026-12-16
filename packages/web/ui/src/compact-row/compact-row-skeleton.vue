<script setup lang="ts">
import Skeleton from "../skeleton/skeleton.vue";
import CompactRow from "./compact-row.vue";

withDefaults(defineProps<{ as?: string }>(), { as: "div" });
</script>

<template>
  <CompactRow
    :as="as"
    data-skeleton=""
    class="pointer-events-none"
    v-bind="{ 'aria-hidden': 'true' }"
  >
    <template #leading><Skeleton shape="icon" /></template>
    <template #title><Skeleton class="w-3/5" /></template>
    <template #meta><Skeleton class="w-1/4" /></template>
  </CompactRow>
</template>

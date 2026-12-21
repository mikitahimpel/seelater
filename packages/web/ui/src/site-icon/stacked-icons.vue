<script setup lang="ts">
import { computed } from "vue";
import SiteIcon from "./site-icon.vue";

const props = withDefaults(defineProps<{ urls: ReadonlyArray<string>; limit?: number }>(), {
  limit: 3,
});

const shown = computed(() => [...new Set(props.urls)].slice(0, props.limit));
</script>

<template>
  <span data-slot="stacked-icons" aria-hidden="true" class="flex shrink-0 items-center">
    <span
      v-for="(url, index) in shown"
      :key="url"
      :class="['flex rounded-[6px] bg-background p-0.5 ring-1 ring-hairline', index > 0 && '-ml-2']"
    >
      <SiteIcon :url="url" />
    </span>
  </span>
</template>

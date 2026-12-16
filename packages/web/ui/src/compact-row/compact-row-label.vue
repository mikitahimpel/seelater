<script setup lang="ts">
import type { HTMLAttributes } from "vue";
import { cn } from "../cn";

const props = withDefaults(
  defineProps<{
    title: string;
    count?: number | string;
    as?: string;
    class?: HTMLAttributes["class"];
  }>(),
  { as: "div" },
);
</script>

<template>
  <component
    :is="as"
    data-slot="compact-row-label"
    :class="
      cn('flex h-7 min-w-0 items-end gap-2 pb-1 text-meta text-muted-foreground', props.class)
    "
  >
    <span class="truncate">{{ title }}</span>
    <span v-if="count !== undefined" class="shrink-0 tabular-nums">{{ count }}</span>
  </component>
</template>

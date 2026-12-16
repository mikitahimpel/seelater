<script setup lang="ts">
import type { HTMLAttributes } from "vue";
import { cn } from "../cn";

const props = defineProps<{
  label: string;
  class?: HTMLAttributes["class"];
}>();
</script>

<template>
  <div
    data-slot="action-bar"
    role="group"
    :aria-label="props.label"
    :class="
      cn(
        'flex flex-wrap items-center gap-2 max-sm:fixed max-sm:inset-x-0 max-sm:bottom-[calc(49px+env(safe-area-inset-bottom))] max-sm:z-10 max-sm:h-14 max-sm:flex-nowrap max-sm:border-t max-sm:border-hairline max-sm:bg-background max-sm:px-4 max-sm:[&>*]:min-w-0 max-sm:[&>*]:flex-1',
        props.class,
      )
    "
  >
    <slot />
  </div>
</template>

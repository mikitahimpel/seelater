<script setup lang="ts">
import type { HTMLAttributes } from "vue";
import { cn } from "../cn";

const props = withDefaults(defineProps<{ nested?: boolean; class?: HTMLAttributes["class"] }>(), {
  nested: false,
});
</script>

<template>
  <div
    data-slot="post-card"
    :data-nested="nested ? '' : undefined"
    :class="
      cn(
        'flex min-w-0 flex-col rounded-card border border-transparent bg-grouped',
        nested ? 'gap-2 p-3' : 'gap-3 p-4 sm:p-5',
        props.class,
      )
    "
  >
    <slot />
  </div>
</template>

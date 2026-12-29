<script setup lang="ts">
import type { HTMLAttributes } from "vue";
import { cn } from "../cn";

const props = defineProps<{ class?: HTMLAttributes["class"] }>();

defineSlots<{
  icon?: () => unknown;
  default: () => unknown;
  action?: () => unknown;
}>();
</script>

<template>
  <div
    data-slot="notice"
    role="status"
    :class="
      cn(
        'flex items-center gap-3 rounded-card border border-transparent bg-grouped py-1 pr-1 pl-4 text-body text-muted-foreground',
        props.class,
      )
    "
  >
    <span v-if="$slots.icon" class="flex shrink-0 [&_svg]:size-4" aria-hidden="true">
      <slot name="icon" />
    </span>
    <p data-slot="notice-text" class="min-w-0 flex-1 py-1.5">
      <slot />
    </p>
    <div v-if="$slots.action" data-slot="notice-action" class="flex shrink-0">
      <slot name="action" />
    </div>
  </div>
</template>

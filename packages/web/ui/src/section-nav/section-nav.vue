<script setup lang="ts">
import type { HTMLAttributes } from "vue";
import { cn } from "../cn";

const props = defineProps<{
  label: string;
  class?: HTMLAttributes["class"];
}>();

defineSlots<{ default?: () => unknown }>();
</script>

<template>
  <nav data-slot="section-nav" :aria-label="label" :class="cn('min-w-0', props.class)">
    <ul class="flex flex-col sm:gap-1">
      <slot />
    </ul>
  </nav>
</template>

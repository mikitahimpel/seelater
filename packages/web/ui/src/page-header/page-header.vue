<script setup lang="ts">
import type { HTMLAttributes } from "vue";
import { cn } from "../cn";

const props = defineProps<{
  title: string;
  subtitle?: string;
  phoneTitle?: string | undefined;
  class?: HTMLAttributes["class"];
}>();

defineSlots<{ actions?: () => unknown; subtitle?: () => unknown }>();
</script>

<template>
  <header
    data-slot="page-header"
    :class="cn('mb-6 flex flex-wrap items-end justify-between gap-x-6 gap-y-4', props.class)"
  >
    <div class="flex min-w-0 flex-col gap-1">
      <h1 class="text-large-title text-foreground">
        <template v-if="phoneTitle">
          <span data-slot="page-header-phone-title" class="sm:hidden">{{ phoneTitle }}</span>
          <span data-slot="page-header-title" class="max-sm:hidden">{{ title }}</span>
        </template>
        <template v-else>{{ title }}</template>
      </h1>
      <p
        v-if="subtitle !== undefined"
        data-slot="page-header-subtitle"
        class="min-h-5 text-body text-muted-foreground"
      >
        <slot name="subtitle">{{ subtitle }}</slot>
      </p>
    </div>
    <div
      v-if="$slots.actions"
      data-slot="page-header-actions"
      class="flex flex-wrap items-center gap-2 max-sm:w-full"
    >
      <slot name="actions" />
    </div>
  </header>
</template>

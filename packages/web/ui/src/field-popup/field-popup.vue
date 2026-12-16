<script setup lang="ts">
defineProps<{
  open: boolean;
  label: string;
  id: string;
}>();

defineSlots<{ default?: () => unknown; panel?: () => unknown; alert?: () => unknown }>();
</script>

<template>
  <div data-slot="field-popup" class="relative">
    <slot />
    <div
      v-if="open"
      data-slot="field-popup-panel"
      class="absolute inset-x-0 top-full z-50 mt-1 flex flex-col rounded-surface border border-hairline bg-popover p-1 text-popover-foreground shadow-(--popover-shadow)"
      @mousedown.prevent
    >
      <ul :id="id" role="listbox" :aria-label="label" class="flex flex-col">
        <slot name="panel" />
      </ul>
      <p
        v-if="$slots.alert"
        role="alert"
        data-slot="field-popup-alert"
        class="px-2 py-1.5 text-meta text-destructive"
      >
        <slot name="alert" />
      </p>
    </div>
  </div>
</template>

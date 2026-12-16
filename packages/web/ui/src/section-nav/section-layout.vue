<script setup lang="ts">
defineSlots<{
  nav?: () => unknown;
  default?: () => unknown;
}>();

defineProps<{
  phone: "nav" | "section";
}>();
</script>

<template>
  <div data-slot="section-layout" class="grid gap-6 sm:grid-cols-[12rem_minmax(0,1fr)] sm:gap-12">
    <div :class="['min-w-0', phone === 'nav' ? undefined : 'max-sm:hidden']">
      <slot name="nav" />
    </div>
    <div
      data-slot="section-layout-section"
      :class="['flex min-w-0 flex-col gap-6', phone === 'section' ? undefined : 'max-sm:hidden']"
    >
      <slot />
    </div>
  </div>
</template>

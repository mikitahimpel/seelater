<script setup lang="ts">
withDefaults(defineProps<{ dark?: boolean }>(), { dark: false });
</script>

<template>
  <main
    data-slot="centered-screen"
    :class="[
      'flex min-h-dvh flex-col items-center justify-center gap-6 overflow-hidden bg-background px-4 text-center text-foreground',
      dark && 'dark',
    ]"
  >
    <slot />
  </main>
</template>

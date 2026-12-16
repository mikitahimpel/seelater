<script setup lang="ts">
const props = withDefaults(defineProps<{ tone?: "surface" | "signal" }>(), { tone: "surface" });
</script>

<template>
  <mark
    data-slot="match-mark"
    :class="[
      'rounded-sm px-0.5 text-foreground',
      props.tone === 'signal' ? 'bg-signal/25' : 'bg-surface',
    ]"
    ><slot
  /></mark>
</template>

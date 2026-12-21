<script setup lang="ts">
import LogoMark from "./logo-mark.vue";

const rings = [
  { radius: 76, order: 0 },
  { radius: 118, order: 1 },
  { radius: 168, order: 2 },
  { radius: 226, order: 3 },
] as const;
</script>

<template>
  <div data-slot="sign-in-mark" class="relative flex size-24 items-center justify-center">
    <svg
      aria-hidden="true"
      viewBox="-240 -240 480 480"
      class="pointer-events-none absolute top-1/2 left-1/2 size-[480px] max-w-none -translate-x-1/2 -translate-y-1/2"
    >
      <circle
        v-for="ring in rings"
        :key="ring.radius"
        class="sign-in-ring"
        :style="{ '--ring': ring.order }"
        cx="0"
        cy="0"
        :r="ring.radius"
        fill="none"
        stroke="var(--signal)"
        stroke-width="1"
      />
    </svg>
    <LogoMark size="lg" class="relative" />
  </div>
</template>

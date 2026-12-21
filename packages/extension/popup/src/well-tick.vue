<script setup lang="ts">
defineProps<{ lit: boolean; sink: boolean }>();
</script>

<template>
  <svg
    :class="['tick', { sink, lit }]"
    viewBox="0 0 16 16"
    width="16"
    height="16"
    aria-hidden="true"
  >
    <rect class="step s1" x="1.5" y="1.5" width="13" height="13" rx="3.5" />
    <rect class="step s2" x="4" y="4" width="8" height="8" rx="2.2" />
    <circle class="core" cx="8" cy="8" r="1.6" />
  </svg>
</template>

<style scoped>
.tick {
  flex-shrink: 0;
  overflow: visible;
}
.step {
  fill: none;
  stroke: var(--muted-foreground);
  stroke-width: 1.2;
  transform-origin: 8px 8px;
}
.core {
  fill: var(--muted-foreground);
  transform-origin: 8px 8px;
}
.lit .core {
  fill: var(--signal);
}
.lit .step {
  stroke: var(--signal);
}
.sink .s1 {
  animation: sink 350ms cubic-bezier(0.32, 0.72, 0, 1) both;
}
.sink .s2 {
  animation: sink 350ms cubic-bezier(0.32, 0.72, 0, 1) 40ms both;
}
.sink .core {
  fill: var(--signal);
  animation: flash 350ms cubic-bezier(0.32, 0.72, 0, 1) 120ms both;
}
@keyframes sink {
  from {
    opacity: 0;
    transform: scale(1.7);
  }
  to {
    opacity: 1;
    transform: scale(1);
  }
}
@keyframes flash {
  0% {
    opacity: 1;
    transform: scale(0.4);
  }
  50% {
    opacity: 1;
    transform: scale(2.2);
  }
  100% {
    opacity: 1;
    transform: scale(1);
  }
}
@media (prefers-reduced-motion: reduce) {
  .sink .s1,
  .sink .s2,
  .sink .core {
    animation: fade 200ms linear both;
  }
  @keyframes fade {
    from {
      opacity: 0;
    }
    to {
      opacity: 1;
    }
  }
}
</style>

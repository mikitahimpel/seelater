<script setup lang="ts">
import { computed } from "vue";
import * as SkeletonWidths from "./skeleton-widths.ts";

const props = withDefaults(
  defineProps<{
    shape?: "line" | "tile";
    lane?: SkeletonWidths.Lane;
    index?: number;
    size?: number;
    radius?: string;
    width?: string | undefined;
  }>(),
  { shape: "line", lane: "body", index: 0, size: 44, radius: "22%", width: undefined },
);

const style = computed(() =>
  props.shape === "tile"
    ? {
        width: props.width ?? `${props.size}px`,
        height: `${props.size}px`,
        borderRadius: props.radius,
      }
    : { width: props.width ?? `${SkeletonWidths.percent(props.lane, props.index)}%` },
);
</script>

<template>
  <span
    :class="['skeleton', shape === 'line' ? `line line-${lane}` : 'tile']"
    aria-hidden="true"
    :style="style"
  />
</template>

<style scoped>
.skeleton {
  display: block;
  flex-shrink: 0;
  background: var(--skeleton);
  animation: skeleton-breathe 1.6s ease-in-out infinite;
}
.line {
  box-sizing: content-box;
  height: 12px;
  max-width: 100%;
  border-block: 4px solid transparent;
  border-radius: 9999px;
  background-clip: padding-box;
}
.line-title {
  height: 14px;
  border-block-width: 3px;
}
.line-meta {
  height: 10px;
  border-block-width: 5px;
}
@keyframes skeleton-breathe {
  0%,
  100% {
    opacity: 1;
  }
  50% {
    opacity: 0.5;
  }
}
@media (prefers-reduced-motion: reduce) {
  .skeleton {
    animation: none;
  }
}
</style>

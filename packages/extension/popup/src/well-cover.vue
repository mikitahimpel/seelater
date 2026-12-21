<script setup lang="ts">
import { computed } from "vue";
import * as WellCover from "./well-cover.ts";

const props = defineProps<{ host: string }>();
const seed = computed(() => WellCover.seed(props.host));
const steps = Array.from({ length: WellCover.stepCount }, (_, index) => index);
</script>

<template>
  <svg class="well" viewBox="0 0 100 100" preserveAspectRatio="xMidYMid slice" aria-hidden="true">
    <rect width="100" height="100" class="well-ground" />
    <g :transform="`translate(${seed.cx} ${seed.cy})`">
      <rect
        v-for="step in steps"
        :key="step"
        class="well-step"
        :x="-(10 + step * 11)"
        :y="-(10 + step * 11)"
        :width="20 + step * 22"
        :height="20 + step * 22"
        :rx="4 + step * 3"
        :transform="`rotate(${seed.turn * step})`"
        :opacity="1 - step * 0.2"
      />
      <circle r="3" class="well-core" :opacity="seed.glow" />
    </g>
  </svg>
</template>

<style scoped>
.well {
  display: block;
  width: 100%;
  height: 100%;
}
.well-ground {
  fill: var(--well-ground);
}
.well-step {
  fill: none;
  stroke: var(--well-step);
  stroke-width: 1.2;
}
.well-core {
  fill: var(--signal);
}
</style>

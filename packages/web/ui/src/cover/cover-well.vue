<script setup lang="ts">
import { computed } from "vue";
import * as SiteCover from "../media-row/site-cover";

const props = withDefaults(defineProps<{ seed?: string }>(), { seed: "" });

const stepTurn = 7;
const turnSpread = 24;
const steps = [
  { size: 74, fill: "var(--well-step-1)" },
  { size: 52, fill: "var(--well-step-2)" },
  { size: 30, fill: "var(--well-step-3)" },
] as const;

const base = computed(() => (SiteCover.hue(props.seed) % turnSpread) - turnSpread / 2);
const turned = computed(() =>
  steps.map((step, index) => ({
    ...step,
    angle: base.value + index * stepTurn,
    offset: 50 - step.size / 2,
  })),
);
</script>

<template>
  <span data-slot="cover-well" aria-hidden="true" class="absolute inset-0 block bg-well">
    <svg viewBox="0 0 100 100" preserveAspectRatio="xMidYMid meet" class="size-full">
      <rect
        v-for="step in turned"
        :key="step.size"
        :x="step.offset"
        :y="step.offset"
        :width="step.size"
        :height="step.size"
        :rx="step.size * 0.26"
        :fill="step.fill"
        :transform="`rotate(${step.angle} 50 50)`"
        stroke="var(--well-hairline)"
        stroke-width="0.6"
      />
      <circle cx="50" cy="50" r="5" fill="var(--signal)" />
    </svg>
  </span>
</template>

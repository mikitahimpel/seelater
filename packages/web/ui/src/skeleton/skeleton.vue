<script setup lang="ts">
import { computed, type HTMLAttributes } from "vue";
import { cn } from "../cn";
import { type Lane, percent } from "./skeleton-widths";

const props = withDefaults(
  defineProps<{
    shape?:
      | "line"
      | "title"
      | "badge"
      | "prose"
      | "thumb"
      | "hero"
      | "control"
      | "chip"
      | "tag"
      | "icon";
    lane?: Lane | undefined;
    index?: number | undefined;
    class?: HTMLAttributes["class"];
  }>(),
  { shape: "line", lane: undefined, index: undefined },
);

const lanePadding = {
  title: "py-[3px]",
  meta: "py-[5px]",
  summary: "py-1",
  body: "py-1",
} as const;

const shapes = {
  line: ["h-5 py-1", "rounded-full"],
  title: ["h-[var(--sl-text-title-line)] py-2", "rounded-full"],
  badge: ["h-5 w-16 py-1", "rounded-full"],
  prose: ["h-[25.6px] py-1.5", "rounded-full"],
  thumb: ["h-[62px] w-[110px] sm:h-[90px] sm:w-[160px]", "rounded-[14px] sm:rounded-[20px]"],
  hero: ["aspect-video max-h-[min(70vh,640px)] max-sm:-mx-4", "rounded-[28px] max-sm:rounded-none"],
  control: ["h-control-md", "rounded-full"],
  chip: ["h-control-sm w-20", "rounded-full"],
  tag: ["h-6 w-14", "rounded-full"],
  icon: ["size-5", "rounded-[4px]"],
} as const;

const widthStyle = computed(() =>
  props.lane === undefined || props.index === undefined
    ? undefined
    : { width: `${percent(props.lane, props.index)}%` },
);
const padding = computed(() =>
  props.shape === "line" && props.lane !== undefined ? lanePadding[props.lane] : undefined,
);
</script>

<template>
  <div
    data-slot="skeleton"
    :data-shape="shape"
    aria-hidden="true"
    :class="cn('shrink-0', shapes[shape][0], padding, props.class)"
    :style="widthStyle"
  >
    <div :class="['size-full animate-skeleton bg-skeleton', shapes[shape][1]]" />
  </div>
</template>

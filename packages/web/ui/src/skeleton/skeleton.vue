<script setup lang="ts">
import type { HTMLAttributes } from "vue";
import { cn } from "../cn";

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
    class?: HTMLAttributes["class"];
  }>(),
  { shape: "line" },
);

const shapes = {
  line: ["h-5 py-1", "rounded-sm"],
  title: ["h-9 py-1.5", "rounded-sm"],
  badge: ["h-5 w-16", "rounded-sm"],
  prose: ["h-[25.6px] py-1.5", "rounded-sm"],
  thumb: ["h-[62px] w-[110px] sm:h-[90px] sm:w-[160px]", "rounded-control"],
  hero: [
    "aspect-video max-h-[min(70vh,640px)] max-sm:-mx-4",
    "rounded-surface max-sm:rounded-none",
  ],
  control: ["h-control-md", "rounded-control"],
  chip: ["h-control-sm w-20", "rounded-control"],
  tag: ["h-6 w-14", "rounded-control"],
  icon: ["size-5", "rounded-[4px]"],
} as const;
</script>

<template>
  <div
    data-slot="skeleton"
    :data-shape="shape"
    aria-hidden="true"
    :class="cn('shrink-0', shapes[shape][0], props.class)"
  >
    <div :class="['size-full animate-pulse bg-hairline', shapes[shape][1]]" />
  </div>
</template>

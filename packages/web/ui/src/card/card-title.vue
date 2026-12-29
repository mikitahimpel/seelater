<script setup lang="ts">
import type { HTMLAttributes } from "vue";
import { cn } from "../cn";

const props = withDefaults(
  defineProps<{ as?: "h2" | "h3" | "h4"; class?: HTMLAttributes["class"] }>(),
  { as: "h3" },
);
</script>

<template>
  <component
    :is="as"
    data-slot="card-title"
    :class="
      cn(
        'text-label group-data-[variant=feature]/card:text-[length:var(--sl-text-title3-size)] group-data-[variant=feature]/card:leading-[var(--sl-text-title3-line)] group-data-[variant=feature]/card:font-semibold',
        props.class,
      )
    "
  >
    <slot />
  </component>
</template>

<script setup lang="ts">
import type { HTMLAttributes } from "vue";
import { cn } from "../cn";

// A grouped surface as on iOS: a quaternary fill, no border. `feature` is the larger card that
// introduces something (the Claude card): 28px corners and 20px inside.
const props = withDefaults(
  defineProps<{ class?: HTMLAttributes["class"]; variant?: "default" | "feature" }>(),
  { variant: "default" },
);
</script>

<template>
  <div
    data-slot="card"
    :data-variant="props.variant"
    :class="
      cn(
        'group/card flex flex-col border border-transparent bg-grouped text-card-foreground',
        props.variant === 'feature' ? 'gap-5 rounded-feature p-5' : 'rounded-card px-4 py-2',
        props.class,
      )
    "
  >
    <slot />
  </div>
</template>

<script setup lang="ts">
import { Primitive, type PrimitiveProps } from "reka-ui";
import type { HTMLAttributes } from "vue";
import { cn } from "../cn";

interface Props extends PrimitiveProps {
  muted?: boolean;
  class?: HTMLAttributes["class"];
}

const props = withDefaults(defineProps<Props>(), { as: "span", muted: false });
</script>

<template>
  <Primitive
    data-slot="list-row-title"
    data-row=""
    :as="as"
    :as-child="asChild"
    :class="
      cn(
        'relative hit-area block h-control-md min-w-0 truncate text-label leading-(--spacing-control-md) text-foreground outline-none sm:flex-1',
        muted && 'text-body leading-(--spacing-control-md) text-muted-foreground',
        props.class,
      )
    "
  >
    <slot />
  </Primitive>
</template>

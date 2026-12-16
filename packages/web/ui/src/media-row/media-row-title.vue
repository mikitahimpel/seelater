<script setup lang="ts">
import { Primitive, type PrimitiveProps } from "reka-ui";
import type { HTMLAttributes } from "vue";
import { cn } from "../cn";

interface Props extends PrimitiveProps {
  stretch?: boolean;
  lines?: 1 | 2;
  class?: HTMLAttributes["class"];
}

const props = withDefaults(defineProps<Props>(), { as: "span", stretch: true, lines: 1 });
</script>

<template>
  <Primitive
    data-slot="media-row-title"
    :data-stretch="stretch ? '' : undefined"
    :data-lines="lines"
    :as="as"
    :as-child="asChild"
    :class="
      cn(
        'line-clamp-2 min-w-0 break-words text-foreground outline-none',
        lines === 2 ? 'text-body' : 'text-row-title sm:line-clamp-1',
        stretch ? 'after:absolute after:inset-0 after:rounded-surface' : 'relative',
        props.class,
      )
    "
  >
    <slot />
  </Primitive>
</template>

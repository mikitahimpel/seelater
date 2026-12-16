<script setup lang="ts">
import { Primitive, type PrimitiveProps } from "reka-ui";
import type { HTMLAttributes } from "vue";
import { cn } from "../cn";

interface Props extends PrimitiveProps {
  class?: HTMLAttributes["class"];
}

const props = withDefaults(defineProps<Props>(), { as: "span" });
</script>

<template>
  <Primitive
    data-slot="compact-row-title"
    :as="as"
    :as-child="asChild"
    :class="cn('relative min-w-0 truncate text-label text-foreground outline-none', props.class)"
  >
    <slot />
  </Primitive>
</template>

<script setup lang="ts">
import { Primitive, type PrimitiveProps } from "reka-ui";

const props = withDefaults(
  defineProps<
    Pick<PrimitiveProps, "as"> & {
      name: string;
      color?: string | undefined;
    }
  >(),
  { as: "span", color: undefined },
);
</script>

<template>
  <Primitive
    data-slot="space-chip"
    :as="props.as"
    v-bind="{ title: `Space: ${props.name}` }"
    class="relative inline-flex h-6 max-w-40 min-w-0 shrink-0 items-center gap-1.5 rounded-control bg-secondary px-2 text-meta whitespace-nowrap text-muted-foreground transition-colors [a&]:hover:text-foreground"
  >
    <span
      v-if="props.color !== undefined"
      aria-hidden="true"
      data-slot="space-dot"
      class="size-1.5 shrink-0 rounded-full"
      :style="{ background: `var(--space-${props.color})` }"
    />
    <span class="truncate"
      ><slot>{{ props.name }}</slot></span
    >
  </Primitive>
</template>

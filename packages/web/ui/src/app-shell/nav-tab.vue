<script setup lang="ts">
import { Primitive, type PrimitiveProps } from "reka-ui";

interface Props extends PrimitiveProps {
  active?: boolean;
  shortcut?: string;
}

const props = withDefaults(defineProps<Props>(), { as: "a", active: false });
</script>

<template>
  <Primitive
    data-slot="nav-tab"
    :as="props.as"
    :as-child="props.asChild"
    :class="[
      'inline-flex h-12 flex-1 items-center justify-center gap-2 border-b-2 text-label whitespace-nowrap transition-colors sm:h-full sm:flex-none',
      active
        ? 'border-foreground text-foreground'
        : 'border-transparent text-muted-foreground hover:text-foreground',
    ]"
  >
    <slot />
  </Primitive>
</template>

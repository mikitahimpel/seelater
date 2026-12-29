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
      'my-1 inline-flex h-10 flex-1 items-center justify-center gap-2 rounded-full text-label whitespace-nowrap transition-colors sm:my-0 sm:h-control-sm sm:flex-none sm:px-3',
      active ? 'bg-sunken text-foreground' : 'text-muted-foreground hover:text-foreground',
    ]"
  >
    <slot />
  </Primitive>
</template>

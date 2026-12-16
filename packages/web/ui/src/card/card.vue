<script setup lang="ts">
import type { HTMLAttributes } from "vue";
import { cn } from "../cn";

const props = defineProps<{ class?: HTMLAttributes["class"] }>();
</script>

<template>
  <div
    data-slot="card"
    :class="
      cn(
        'flex flex-col rounded-surface border border-hairline bg-card px-4 py-2 text-card-foreground',
        props.class,
      )
    "
  >
    <slot />
  </div>
</template>

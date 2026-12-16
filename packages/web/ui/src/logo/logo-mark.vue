<script setup lang="ts">
import markUrl from "./seelater-mark.svg";
import smallMarkUrl from "./seelater-mark-sm.svg";

const props = withDefaults(defineProps<{ size?: "sm" | "md" | "lg"; label?: string }>(), {
  size: "sm",
  label: "",
});

const sizes = { sm: 28, md: 44, lg: 96 } as const;
</script>

<template>
  <img
    data-slot="logo-mark"
    :data-size="props.size"
    :src="props.size === 'lg' ? markUrl : smallMarkUrl"
    :alt="props.label"
    :width="sizes[props.size]"
    :height="sizes[props.size]"
    class="block shrink-0 data-[size=lg]:size-24 data-[size=md]:size-11 data-[size=sm]:size-7"
    draggable="false"
  />
</template>

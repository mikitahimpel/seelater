<script setup lang="ts">
import { Primitive, type PrimitiveProps } from "reka-ui";
import LogoMark from "../logo/logo-mark.vue";

const props = withDefaults(defineProps<PrimitiveProps & { size?: "md" | "xl" }>(), {
  as: "span",
  size: "md",
});
</script>

<template>
  <Primitive
    data-slot="wordmark"
    :data-size="props.size"
    :as="props.as"
    :as-child="props.asChild"
    class="inline-flex shrink-0 items-center gap-2.5 text-[21px] leading-none font-semibold tracking-[-0.05em] text-foreground data-[size=xl]:gap-3.5 data-[size=xl]:text-[38px]"
  >
    <slot>
      <LogoMark :size="props.size === 'xl' ? 'md' : 'sm'" />
      <span>SeeLater</span>
    </slot>
  </Primitive>
</template>

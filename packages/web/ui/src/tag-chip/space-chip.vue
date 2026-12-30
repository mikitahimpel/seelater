<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import { Primitive, type PrimitiveProps } from "reka-ui";

const i18n = useI18n();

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
    v-bind="{ title: i18n.t('ui.space', { name: props.name }) }"
    class="relative inline-flex h-6 max-w-40 min-w-0 shrink-0 items-center gap-1.5 rounded-pill bg-muted px-2.5 text-meta whitespace-nowrap text-muted-foreground transition-colors [a&]:hover:text-foreground"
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

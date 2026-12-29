<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import { Primitive, type PrimitiveProps } from "reka-ui";
import type { HTMLAttributes } from "vue";
import { cn } from "../cn";

const i18n = useI18n();

interface Props extends PrimitiveProps {
  selected?: boolean;
  unread?: boolean;
  metaFirst?: boolean;
  class?: HTMLAttributes["class"];
}

const props = withDefaults(defineProps<Props>(), {
  as: "div",
  selected: false,
  unread: false,
  metaFirst: false,
});

defineSlots<{
  thumb?: () => unknown;
  title?: () => unknown;
  meta?: () => unknown;
  summary?: () => unknown;
  tags?: () => unknown;
  actions?: () => unknown;
}>();

const metaLine =
  "flex h-5 min-w-0 items-center overflow-hidden text-meta whitespace-nowrap text-muted-foreground [&>*]:shrink-0 [&>[data-shrink]]:min-w-0 [&>[data-shrink]]:shrink-[1000000] [&>[data-shrink]]:truncate [&>*+*]:before:mx-1.5 [&>*+*]:before:content-['·'] [&>*:first-child]:min-w-0 [&>*:first-child]:shrink [&>*:first-child]:truncate";
</script>

<template>
  <Primitive
    data-slot="media-row"
    data-media-row=""
    :data-state="selected ? 'selected' : undefined"
    :data-meta-first="metaFirst ? '' : undefined"
    :as="as"
    :as-child="asChild"
    :class="
      cn(
        'relative grid grid-cols-[110px_minmax(0,1fr)] grid-rows-[auto_1fr] gap-x-3 gap-y-0.5 rounded-surface border border-transparent py-3 transition-colors has-[[data-slot=media-row-title]:focus-visible]:outline-2 has-[[data-slot=media-row-title]:focus-visible]:outline-offset-0 has-[[data-slot=media-row-title]:focus-visible]:outline-ring/40 sm:grid-cols-[160px_minmax(0,1fr)] sm:gap-x-4 sm:px-[11px] sm:py-[11px] sm:hover:bg-grouped',
        $slots.tags ? 'sm:grid-rows-[20px_20px_20px_24px]' : 'sm:grid-rows-[33px_20px_20px_11px]',
        selected && 'tactile-row-selected max-sm:-mx-2 max-sm:px-[7px]',
        props.class,
      )
    "
  >
    <div
      data-slot="media-row-thumb"
      class="col-start-1 row-span-2 row-start-1 h-[62px] sm:row-span-4 sm:h-[90px]"
    >
      <slot name="thumb" />
    </div>
    <div
      data-slot="media-row-title-line"
      :class="
        cn(
          'col-start-2 flex min-w-0 items-start gap-2',
          metaFirst ? 'row-start-2 sm:row-span-2 sm:h-10' : 'row-start-1 sm:h-5',
          !$slots.tags && !metaFirst && 'sm:self-end',
        )
      "
    >
      <span
        v-if="unread && !metaFirst"
        data-slot="media-row-unread"
        role="img"
        :aria-label="i18n.t('ui.row.unread')"
        class="mt-[7px] size-1.5 shrink-0 rounded-full bg-signal"
      />
      <slot name="title" />
    </div>
    <div
      v-if="metaFirst"
      data-slot="media-row-meta-line"
      class="col-start-2 row-start-1 flex h-5 min-w-0 items-center gap-2"
    >
      <span
        v-if="unread"
        data-slot="media-row-unread"
        role="img"
        :aria-label="i18n.t('ui.row.unread')"
        class="size-1.5 shrink-0 rounded-full bg-signal"
      />
      <div data-slot="media-row-meta" :class="cn(metaLine, 'flex-1')">
        <slot name="meta" />
      </div>
    </div>
    <div
      v-else
      data-slot="media-row-meta"
      :class="cn(metaLine, 'col-start-2 row-start-2 self-start')"
    >
      <slot name="meta" />
    </div>
    <div
      v-if="!metaFirst"
      data-slot="media-row-summary"
      class="col-start-2 row-start-3 h-5 min-w-0 truncate text-body text-muted-foreground max-sm:hidden"
    >
      <slot name="summary" />
    </div>
    <div
      v-if="$slots.tags"
      data-slot="media-row-tags"
      class="col-span-2 col-start-1 row-start-3 mt-1.5 h-6 min-w-0 sm:col-span-1 sm:col-start-2 sm:row-start-4 sm:mt-0"
    >
      <slot name="tags" />
    </div>
    <div
      v-if="selected && $slots.actions"
      data-slot="media-row-actions"
      class="relative col-span-2 col-start-1 row-start-4 flex flex-wrap items-center gap-2 pt-1.5 sm:col-span-1 sm:col-start-2 sm:row-start-5"
    >
      <slot name="actions" />
    </div>
  </Primitive>
</template>

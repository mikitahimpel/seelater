<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import { BadgeCheck } from "@lucide/vue";
import Avatar from "../avatar/avatar.vue";

const i18n = useI18n();

const props = withDefaults(
  defineProps<{
    name: string;
    handle: string;
    avatar?: string | null | undefined;
    verified?: boolean;
    size?: "row" | "card" | "quote";
    href?: string | undefined;
  }>(),
  { avatar: undefined, verified: false, size: "card", href: undefined },
);

defineSlots<{
  meta?: () => unknown;
}>();
</script>

<template>
  <span
    v-if="size === 'row'"
    data-slot="post-byline"
    data-size="row"
    class="flex min-w-0 items-center gap-1.5"
  >
    <Avatar :src="avatar" :name="name" size="xs" />
    <span data-slot="post-author-name" class="min-w-0 truncate font-medium text-foreground">{{
      name
    }}</span>
    <BadgeCheck
      v-if="verified"
      data-slot="post-verified"
      :aria-label="i18n.t('ui.post.verified')"
      class="size-3.5 shrink-0 text-signal"
    />
    <span data-slot="post-author-handle" class="min-w-0 shrink-[1000000] truncate"
      >@{{ handle }}</span
    >
  </span>
  <div
    v-else
    data-slot="post-byline"
    :data-size="size"
    :class="['flex min-w-0 items-center', size === 'card' ? 'gap-3' : 'gap-2']"
  >
    <Avatar :src="avatar" :name="name" :size="size === 'card' ? 'md' : 'sm'" />
    <component
      :is="props.href === undefined ? 'div' : 'a'"
      v-bind="
        props.href === undefined
          ? {}
          : { href: props.href, target: '_blank', rel: 'noopener noreferrer' }
      "
      :class="[
        'group/byline flex min-w-0 rounded-sm outline-none focus-visible:ring-2 focus-visible:ring-ring/40',
        size === 'card' ? 'flex-col' : 'items-center gap-1.5',
      ]"
    >
      <span class="flex min-w-0 items-center gap-1">
        <span
          data-slot="post-author-name"
          :class="[
            'min-w-0 truncate text-foreground',
            size === 'card' ? 'text-row-title' : 'text-label',
            props.href !== undefined && 'group-hover/byline:underline',
          ]"
          >{{ name }}</span
        >
        <BadgeCheck
          v-if="verified"
          data-slot="post-verified"
          :aria-label="i18n.t('ui.post.verified')"
          class="size-4 shrink-0 text-signal"
        />
      </span>
      <span
        class="flex min-w-0 items-center text-meta whitespace-nowrap text-muted-foreground [&>*+*]:before:mx-1.5 [&>*+*]:before:content-['·']"
      >
        <span data-slot="post-author-handle" class="min-w-0 truncate">@{{ handle }}</span>
        <slot name="meta" />
      </span>
    </component>
  </div>
</template>

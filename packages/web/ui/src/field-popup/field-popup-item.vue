<script setup lang="ts">
defineProps<{
  id: string;
  active?: boolean;
  label?: string;
}>();
const emit = defineEmits<{ pick: [] }>();

defineSlots<{
  default?: () => unknown;
  icon?: () => unknown;
  note?: () => unknown;
  trailing?: () => unknown;
}>();
</script>

<template>
  <li
    :id="id"
    role="option"
    :aria-selected="active === true"
    :aria-label="label"
    data-slot="field-popup-item"
    :data-active="active || undefined"
    class="flex items-center gap-1 rounded-control pr-1 hover:bg-accent data-[active]:bg-accent"
  >
    <button
      type="button"
      tabindex="-1"
      data-slot="field-popup-pick"
      data-row
      class="flex h-control-lg min-w-0 flex-1 cursor-default items-center gap-2 rounded-control px-2 text-left text-body text-foreground outline-hidden sm:h-control-md [&_svg]:size-4 [&_svg]:shrink-0 [&_svg]:text-muted-foreground"
      @click="emit('pick')"
    >
      <slot name="icon" />
      <span class="min-w-0 flex-1 truncate"><slot /></span>
      <span v-if="$slots.note" class="shrink-0 text-meta text-muted-foreground"
        ><slot name="note"
      /></span>
    </button>
    <slot name="trailing" />
  </li>
</template>

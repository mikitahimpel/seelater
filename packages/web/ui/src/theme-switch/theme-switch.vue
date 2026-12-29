<script setup lang="ts">
import { Monitor, Moon, Sun } from "@lucide/vue";
import { type ComponentPublicInstance, ref } from "vue";
import { type ThemeChoice, themeChoices } from "./theme-choice.ts";

// Words come from the caller (the app's catalog): the group's name and one per choice.
const props = defineProps<{
  label: string;
  choiceLabels: Readonly<Record<ThemeChoice, string>>;
}>();
const model = defineModel<ThemeChoice>({ required: true });

const options = [
  { value: "system", icon: Monitor },
  { value: "light", icon: Sun },
  { value: "dark", icon: Moon },
] as const satisfies ReadonlyArray<{ value: ThemeChoice; icon: unknown }>;

const KEY_STEPS: Record<string, number> = {
  ArrowRight: 1,
  ArrowDown: 1,
  ArrowLeft: -1,
  ArrowUp: -1,
};

const buttons = ref<Array<HTMLButtonElement>>([]);
const setButton = (index: number) => (el: Element | ComponentPublicInstance | null) => {
  if (el instanceof HTMLButtonElement) buttons.value[index] = el;
};

const targetIndex = (key: string, index: number): number | undefined => {
  if (key === "Home") return 0;
  if (key === "End") return themeChoices.length - 1;
  const step = KEY_STEPS[key];
  if (step === undefined) return undefined;
  return (index + step + themeChoices.length) % themeChoices.length;
};

const onKeydown = (event: KeyboardEvent, index: number) => {
  const next = targetIndex(event.key, index);
  const option = next === undefined ? undefined : options[next];
  if (next === undefined || option === undefined) return;
  event.preventDefault();
  model.value = option.value;
  buttons.value[next]?.focus();
};
</script>

<template>
  <div
    role="radiogroup"
    :aria-label="props.label"
    data-slot="theme-switch"
    class="inline-flex h-control-sm shrink-0 items-stretch rounded-full bg-[var(--sl-color-fill-tertiary)]"
  >
    <button
      v-for="(option, index) in options"
      :key="option.value"
      :ref="setButton(index)"
      type="button"
      role="radio"
      :aria-checked="option.value === model"
      :aria-label="props.choiceLabels[option.value]"
      :title="props.choiceLabels[option.value]"
      :tabindex="option.value === model ? 0 : -1"
      :data-choice="option.value"
      :class="[
        'relative hit-area inline-flex size-control-sm items-center justify-center rounded-full transition-colors',
        option.value === model ? 'text-foreground' : 'text-muted-foreground hover:text-foreground',
      ]"
      @click="model = option.value"
      @keydown="onKeydown($event, index)"
    >
      <span
        v-if="option.value === model"
        aria-hidden="true"
        class="pointer-events-none absolute inset-[2px] rounded-full bg-[var(--sl-color-surface-raised)] shadow-[0_1px_2px_rgb(0_0_0/0.12),0_0_0_0.5px_rgb(0_0_0/0.04)]"
      />
      <component :is="option.icon" aria-hidden="true" class="relative size-4" />
    </button>
  </div>
</template>

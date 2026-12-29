<script setup lang="ts">
import { useAtomSet, useAtomValue } from "@effect/atom-vue";
import { useI18n } from "@seelater/web-i18n/i18n";
import * as Theme from "@seelater/web-platform/theme";
import * as ThemeAtoms from "@seelater/web-settings/theme-atoms";
import type { ThemeChoice } from "@seelater/web-ui/theme-choice";
import ThemeSwitch from "@seelater/web-ui/theme-switch";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import { computed } from "vue";

const i18n = useI18n();
const theme = useAtomValue(() => ThemeAtoms.state);
const setPreference = useAtomSet(() => ThemeAtoms.setPreference);

const choice = computed<ThemeChoice>({
  get: () =>
    AsyncResult.isSuccess(theme.value) ? theme.value.value.preference : Theme.defaultPreference,
  set: (value) => setPreference(value),
});
</script>

<template>
  <ThemeSwitch
    v-model="choice"
    :label="i18n.t('shell.menu.theme')"
    :choice-labels="{
      system: i18n.t('shell.theme.system'),
      light: i18n.t('shell.theme.light'),
      dark: i18n.t('shell.theme.dark'),
    }"
  />
</template>

<script setup lang="ts">
import { useAtomSet, useAtomValue } from "@effect/atom-vue";
import { useI18n } from "@seelater/web-i18n/i18n";
import Button from "@seelater/web-ui/button";
import Card from "@seelater/web-ui/card";
import CardDescription from "@seelater/web-ui/card-description";
import CardFooter from "@seelater/web-ui/card-footer";
import CardTitle from "@seelater/web-ui/card-title";
import LogoMark from "@seelater/web-ui/logo-mark";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import { computed } from "vue";
import { RouterLink } from "vue-router";
import * as ConnectAtoms from "./connect-atoms.ts";
import CopyValue from "./guides/copy-value.vue";

const i18n = useI18n();
const info = useAtomValue(() => ConnectAtoms.info);
const dismissed = useAtomValue(() => ConnectAtoms.claudeCardDismissed);
const dismiss = useAtomSet(() => ConnectAtoms.dismissClaudeCard);

const mcpUrl = computed(() =>
  AsyncResult.isSuccess(info.value) && typeof info.value.value.mcpUrl === "string"
    ? info.value.value.mcpUrl
    : undefined,
);
const visible = computed(
  () =>
    mcpUrl.value !== undefined &&
    AsyncResult.isSuccess(dismissed.value) &&
    dismissed.value.value === false,
);

const questions = [
  "connect.claudeCard.question.housing",
  "connect.claudeCard.question.save",
  "connect.claudeCard.question.tabs",
] as const;
</script>

<!-- As the iPhone app's UseWithClaudeCard: the mark and a title, the address to copy, then the
     steps as plain numbered text and what to ask. -->
<template>
  <Card
    v-if="visible"
    variant="feature"
    data-slot="claude-card"
    v-bind="{ 'aria-label': i18n.t('connect.claudeCard.label'), role: 'region' }"
  >
    <div class="flex items-center gap-3">
      <LogoMark size="md" />
      <div class="flex min-w-0 flex-col gap-1">
        <CardTitle as="h2">{{ i18n.t("connect.claudeCard.title") }}</CardTitle>
        <CardDescription>{{ i18n.t("connect.claudeCard.description") }}</CardDescription>
      </div>
    </div>

    <ol class="flex flex-col gap-4" data-slot="claude-steps">
      <li class="flex gap-3">
        <span class="text-label text-muted-foreground" aria-hidden="true">{{
          i18n.number(1)
        }}</span>
        <div class="flex min-w-0 flex-1 flex-col gap-2">
          <span class="text-label">{{ i18n.t("connect.claudeCard.copyStep") }}</span>
          <CopyValue
            v-if="mcpUrl !== undefined"
            :label="i18n.t('connect.claudeCard.address')"
            :value="mcpUrl"
          />
        </div>
      </li>
      <li class="flex gap-3">
        <span class="text-label text-muted-foreground" aria-hidden="true">{{
          i18n.number(2)
        }}</span>
        <div class="flex min-w-0 flex-col gap-1">
          <span class="text-label">{{ i18n.t("connect.claudeCard.addStep") }}</span>
          <p class="text-body text-muted-foreground">
            {{ i18n.t("connect.claudeCard.addDetail") }}
          </p>
        </div>
      </li>
      <li class="flex gap-3">
        <span class="text-label text-muted-foreground" aria-hidden="true">{{
          i18n.number(3)
        }}</span>
        <div class="flex min-w-0 flex-col gap-1">
          <span class="text-label">{{ i18n.t("connect.claudeCard.askStep") }}</span>
          <ul
            class="flex flex-col gap-1 text-body text-muted-foreground"
            data-slot="claude-questions"
          >
            <li v-for="question in questions" :key="question">{{ i18n.t(question) }}</li>
          </ul>
        </div>
      </li>
    </ol>

    <CardFooter>
      <Button as-child variant="secondary" size="sm">
        <RouterLink :to="{ name: 'settings-devices', query: { guide: 'claude' } }">
          {{ i18n.t("connect.claudeCard.openGuide") }}
        </RouterLink>
      </Button>
      <Button as-child variant="ghost" size="sm">
        <button type="button" data-action="dismiss-claude-card" @click="dismiss()">
          {{ i18n.t("connect.claudeCard.notNow") }}
        </button>
      </Button>
    </CardFooter>
  </Card>
</template>

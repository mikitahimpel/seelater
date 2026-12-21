<script setup lang="ts">
import { useAtomSet, useAtomValue } from "@effect/atom-vue";
import Button from "@seelater/web-ui/button";
import Card from "@seelater/web-ui/card";
import CardContent from "@seelater/web-ui/card-content";
import CardDescription from "@seelater/web-ui/card-description";
import CardFooter from "@seelater/web-ui/card-footer";
import CardHeader from "@seelater/web-ui/card-header";
import CardTitle from "@seelater/web-ui/card-title";
import StepList from "@seelater/web-ui/step-list";
import Step from "@seelater/web-ui/step";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import { computed } from "vue";
import { RouterLink } from "vue-router";
import * as ConnectAtoms from "./connect-atoms.ts";
import CopyValue from "./guides/copy-value.vue";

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
  "What did I save about housing last month?",
  "Save https://example.com to SeeLater.",
  "Which tabs have I had open for weeks?",
] as const;
</script>

<template>
  <Card
    v-if="visible"
    data-slot="claude-card"
    v-bind="{ 'aria-label': 'Use with Claude', role: 'region' }"
  >
    <CardHeader>
      <CardTitle as="h2">Use SeeLater with Claude</CardTitle>
      <CardDescription>Ask your saved links and open tabs in a chat.</CardDescription>
    </CardHeader>
    <CardContent>
      <StepList>
        <Step :number="1" title="Copy the connector address">
          <CopyValue v-if="mcpUrl !== undefined" label="Connector address" :value="mcpUrl" />
        </Step>
        <Step :number="2" title="Add it to Claude">
          <p class="text-body text-muted-foreground">
            Settings → Connectors → Add custom connector, paste the address, choose Add.
          </p>
        </Step>
        <Step :number="3" title="Sign in and ask">
          <ul
            class="flex flex-col gap-1 text-body text-muted-foreground"
            data-slot="claude-questions"
          >
            <li v-for="question in questions" :key="question">“{{ question }}”</li>
          </ul>
        </Step>
      </StepList>
    </CardContent>
    <CardFooter>
      <Button as-child variant="secondary" size="sm">
        <RouterLink :to="{ name: 'settings-devices', query: { guide: 'claude' } }">
          Open the guide
        </RouterLink>
      </Button>
      <Button as-child variant="ghost" size="sm">
        <button type="button" data-action="dismiss-claude-card" @click="dismiss()">Not now</button>
      </Button>
    </CardFooter>
  </Card>
</template>

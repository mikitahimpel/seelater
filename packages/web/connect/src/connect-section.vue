<script setup lang="ts">
import { injectRegistry, useAtomValue } from "@effect/atom-vue";
import Button from "@seelater/web-ui/button";
import ErrorState from "@seelater/web-ui/error-state";
import ListRow from "@seelater/web-ui/list-row";
import ListRowTitle from "@seelater/web-ui/list-row-title";
import SectionHeader from "@seelater/web-ui/section-header";
import ListRowSkeleton from "@seelater/web-ui/list-row-skeleton";
import StatusDot from "@seelater/web-ui/status-dot";
import { useDelayedLoading, useRevealed } from "@seelater/web-ui/use-delayed-loading";
import * as DateTime from "effect/DateTime";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import { type Component, computed } from "vue";
import { RouterLink, useRouter } from "vue-router";
import * as ConnectAtoms from "./connect-atoms.ts";
import * as ConnectStatus from "./connect-status.ts";
import { settingsDevices } from "./routes.ts";
import ClaudeGuide from "./guides/claude-guide.vue";
import ExtensionGuide from "./guides/extension-guide.vue";
import IphoneGuide from "./guides/iphone-guide.vue";
import MacGuide from "./guides/mac-guide.vue";

defineProps<{
  guide?: ConnectStatus.Source | undefined;
}>();

const sources: ReadonlyArray<{
  readonly id: ConnectStatus.Source;
  readonly title: string;
  readonly guide: Component;
}> = [
  { id: "iphone", title: "iPhone / iPad", guide: IphoneGuide },
  { id: "extension", title: "Zen", guide: ExtensionGuide },
  { id: "mac", title: "Mac", guide: MacGuide },
  { id: "claude", title: "Claude", guide: ClaudeGuide },
];

const router = useRouter();
const to = (guide?: ConnectStatus.Source) => ({
  name: settingsDevices,
  query: guide === undefined ? {} : { guide },
});
const close = () => router.push(to());
const registry = injectRegistry();
const snapshot = useAtomValue(() => ConnectAtoms.snapshot);
const loading = useDelayedLoading(() => AsyncResult.isInitial(snapshot.value));
const revealed = useRevealed(loading);
const retry = () => ConnectAtoms.refresh(registry);
const now = computed(() => {
  void snapshot.value;
  return DateTime.nowUnsafe();
});

const statuses = computed(() => {
  const current = snapshot.value;
  if (!AsyncResult.isSuccess(current)) return undefined;
  return new Map(
    ConnectStatus.sources.map((source) => [source, ConnectStatus.status(source, current.value)]),
  );
});
const count = computed(() => {
  if (statuses.value === undefined) return {};
  const connected = [...statuses.value.values()].filter(
    (status) => status._tag === "Connected",
  ).length;
  return { count: `${connected} of ${sources.length} connected` };
});
</script>

<template>
  <section id="connections" aria-label="Devices & connections" class="flex flex-col gap-1">
    <SectionHeader title="Connections" v-bind="count" />

    <ul
      v-if="loading || AsyncResult.isInitial(snapshot)"
      aria-busy="true"
      :data-state="loading ? 'loading' : undefined"
      :class="loading ? undefined : 'invisible'"
    >
      <ListRowSkeleton
        v-for="(source, n) in sources"
        :key="source.id"
        as="li"
        leading
        trailing
        :index="n"
      />
    </ul>
    <ErrorState
      v-else-if="AsyncResult.isFailure(snapshot)"
      title="Couldn't load your devices"
      @retry="retry"
    />
    <ul v-else aria-label="Sources" :class="revealed && 'content-in'">
      <ListRow
        v-for="source in sources"
        :key="source.id"
        as="li"
        :selected="guide === source.id"
        :data-source="source.id"
        :data-status="statuses?.get(source.id)?._tag"
      >
        <template #leading>
          <StatusDot :tone="statuses?.get(source.id)?._tag === 'Connected' ? 'signal' : 'muted'" />
        </template>
        <template #title>
          <ListRowTitle as-child>
            <RouterLink
              :to="guide === source.id ? to() : to(source.id)"
              :aria-expanded="guide === source.id"
              >{{ source.title }}</RouterLink
            >
          </ListRowTitle>
        </template>
        <template #meta>
          <span
            data-test="status"
            class="max-w-full truncate"
            :title="ConnectStatus.describe(source.id, statuses!.get(source.id)!, now)"
            >{{ ConnectStatus.describe(source.id, statuses!.get(source.id)!, now) }}</span
          >
        </template>
        <template v-if="guide !== source.id" #trailing>
          <Button as-child variant="secondary" size="sm">
            <RouterLink :to="to(source.id)" data-action="set-up">
              {{ statuses?.get(source.id)?._tag === "Connected" ? "Add another" : "Set up" }}
            </RouterLink>
          </Button>
        </template>
        <component :is="source.guide" v-if="guide === source.id" />
        <template #actions>
          <Button as-child variant="ghost" size="sm">
            <button type="button" data-action="close" @click="close">Close</button>
          </Button>
        </template>
      </ListRow>
    </ul>
    <slot />
  </section>
</template>

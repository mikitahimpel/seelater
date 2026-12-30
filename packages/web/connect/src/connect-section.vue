<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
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

const i18n = useI18n();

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

// Browsers the extension doesn't support yet: listed so people know they are on the way.
const comingSoon: ReadonlyArray<{ readonly id: string; readonly title: string }> = [
  { id: "chrome", title: "Chrome" },
];
const rowCount = sources.length + comingSoon.length;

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
const connected = (source: ConnectStatus.Source): boolean =>
  statuses.value?.get(source)?._tag === "Connected";
const count = computed(() => {
  if (statuses.value === undefined) return {};
  const connectedCount = ConnectStatus.sources.filter(connected).length;
  return { count: i18n.t("connect.count", { connected: connectedCount, total: sources.length }) };
});
</script>

<template>
  <section
    id="connections"
    :aria-label="i18n.t('settings.section.devices')"
    class="flex flex-col gap-1"
  >
    <SectionHeader :title="i18n.t('connect.title')" v-bind="count" />

    <ul
      v-if="loading || AsyncResult.isInitial(snapshot)"
      aria-busy="true"
      :data-state="loading ? 'loading' : undefined"
      :class="loading ? undefined : 'invisible'"
    >
      <ListRowSkeleton v-for="n in rowCount" :key="n" as="li" leading trailing :index="n - 1" />
    </ul>
    <ErrorState
      v-else-if="AsyncResult.isFailure(snapshot)"
      :title="i18n.t('connect.loadFailed')"
      @retry="retry"
    />
    <ul v-else :aria-label="i18n.t('connect.sources')" :class="revealed && 'content-in'">
      <ListRow
        v-for="source in sources"
        :key="source.id"
        as="li"
        :selected="guide === source.id"
        :data-source="source.id"
        :data-status="statuses?.get(source.id)?._tag"
      >
        <template #leading>
          <StatusDot :tone="connected(source.id) ? 'signal' : 'muted'" />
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
            :title="ConnectStatus.describe(source.id, statuses!.get(source.id)!, now, i18n)"
            >{{ ConnectStatus.describe(source.id, statuses!.get(source.id)!, now, i18n) }}</span
          >
        </template>
        <template v-if="guide !== source.id" #trailing>
          <Button as-child variant="secondary" size="sm">
            <RouterLink :to="to(source.id)" data-action="set-up">
              {{ i18n.t(connected(source.id) ? "connect.addAnother" : "connect.setUp") }}
            </RouterLink>
          </Button>
        </template>
        <component :is="source.guide" v-if="guide === source.id" />
        <template #actions>
          <Button as-child variant="ghost" size="sm">
            <button type="button" data-action="close" @click="close">
              {{ i18n.t("connect.close") }}
            </button>
          </Button>
        </template>
      </ListRow>
      <ListRow
        v-for="source in comingSoon"
        :key="source.id"
        as="li"
        :data-source="source.id"
        data-status="ComingSoon"
      >
        <template #leading>
          <StatusDot tone="muted" />
        </template>
        <template #title>
          <ListRowTitle>{{ source.title }}</ListRowTitle>
        </template>
        <template #meta>
          <span data-test="status" class="max-w-full truncate">{{
            i18n.t("connect.comingSoon")
          }}</span>
        </template>
      </ListRow>
    </ul>
    <slot />
  </section>
</template>

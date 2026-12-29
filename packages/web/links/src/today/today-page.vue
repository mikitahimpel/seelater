<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import * as AtomVue from "@effect/atom-vue";
import { Sun } from "@lucide/vue";
import type * as Link from "@seelater/contracts-domain/link";
import ClaudeCard from "@seelater/web-connect/claude-card";
import * as MembersAtoms from "@seelater/web-settings/members-atoms";
import Button from "@seelater/web-ui/button";
import EmptyState from "@seelater/web-ui/empty-state";
import ErrorState from "@seelater/web-ui/error-state";
import Kbd from "@seelater/web-ui/kbd";
import MediaRowSkeleton from "@seelater/web-ui/media-row-skeleton";
import PageHeader from "@seelater/web-ui/page-header";
import Toaster from "@seelater/web-ui/toaster";
import { useDelayedLoading, useRevealed } from "@seelater/web-ui/use-delayed-loading";
import * as DateTime from "effect/DateTime";
import * as Exit from "effect/Exit";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import * as Atom from "effect/reactivity/Atom";
import { computed, onMounted, ref } from "vue";
import { RouterLink, useRouter } from "vue-router";
import * as LinksAtoms from "../links-atoms.ts";
import * as InboxShortcuts from "../list/inbox-shortcuts.ts";
import LinkRow from "../list/link-row.vue";
import * as TodayAtoms from "./today-atoms.ts";
import * as TodayView from "./today-view.ts";

const i18n = useI18n();

const registry = AtomVue.injectRegistry();
const router = useRouter();

const digest = AtomVue.useAtomValue(() => TodayAtoms.digest);
const ids = computed(() =>
  AsyncResult.isSuccess(digest.value) && digest.value.value !== null
    ? TodayAtoms.pickIds(digest.value.value)
    : [],
);
type Picks = Atom.Atom<AsyncResult.AsyncResult<ReadonlyArray<Link.Link>, unknown>>;
const nothing: Picks = Atom.make(AsyncResult.initial<ReadonlyArray<Link.Link>, unknown>());
const picked = AtomVue.useAtomValue((): Picks => TodayAtoms.picksOf(ids.value) ?? nothing);

const profile = AtomVue.useAtomValue(() => MembersAtoms.profile);
const name = computed(() =>
  AsyncResult.isSuccess(profile.value) ? profile.value.value.displayName : undefined,
);
const greeting = computed(() => TodayView.greeting(new Date().getHours(), name.value, i18n));

const devices = AtomVue.useAtomValue(() => LinksAtoms.devices);
const deviceName = (link: Link.Link) =>
  link.sourceDeviceId === null || !AsyncResult.isSuccess(devices.value)
    ? undefined
    : devices.value.value.find((device) => device.id === link.sourceDeviceId)?.name;

const view = computed(() => {
  if (AsyncResult.isFailure(digest.value)) return { state: "error" as const };
  if (!AsyncResult.isSuccess(digest.value)) return { state: "loading" as const };
  if (ids.value.length === 0) return { state: "empty" as const };
  if (AsyncResult.isFailure(picked.value)) return { state: "error" as const };
  if (!AsyncResult.isSuccess(picked.value)) return { state: "loading" as const };
  const links = picked.value.value;
  return links.length === 0
    ? { state: "empty" as const }
    : { state: "picks" as const, links, now: DateTime.nowUnsafe() };
});

const loading = useDelayedLoading(() => view.value.state === "loading");
const revealed = useRevealed(loading);
const retry = () => {
  registry.refresh(TodayAtoms.digest);
};

const subtitle = computed(() =>
  view.value.state === "picks" ? TodayView.progress(view.value.links, i18n) : "",
);

const selectedId = ref<Link.LinkId>();
const links = computed(() => (view.value.state === "picks" ? view.value.links : []));
const selectedIndex = computed(() => links.value.findIndex((link) => link.id === selectedId.value));
const select = (index: number) => {
  const link = links.value[Math.min(Math.max(index, 0), links.value.length - 1)];
  if (link !== undefined) selectedId.value = link.id;
};

const toggleDone = AtomVue.useAtomSet(() => LinksAtoms.toggleDone, { mode: "promiseExit" });
const failed = ref(false);
const sunk = ref<ReadonlySet<Link.LinkId>>(new Set());
const done = async (link: Link.Link) => {
  failed.value = false;
  const exit = await toggleDone(link);
  failed.value = Exit.isFailure(exit);
  if (Exit.isSuccess(exit)) {
    const next = new Set(sunk.value);
    if (exit.value === "done") next.add(link.id);
    else next.delete(link.id);
    sunk.value = next;
  }
};

const run = (command: InboxShortcuts.Command) => {
  const link = links.value[selectedIndex.value];
  switch (command) {
    case "next":
      return select(selectedIndex.value + 1);
    case "previous":
      return select(selectedIndex.value === -1 ? 0 : selectedIndex.value - 1);
    case "open":
      return link && router.push({ name: "link-details", params: { id: link.id } });
    case "done":
      return link && done(link);
  }
};
const listen = AtomVue.useAtomSet(() => InboxShortcuts.listen);
onMounted(() => listen({ run }));

const linkToasts = AtomVue.useAtomValue(() => LinksAtoms.toasts);
const toasts = computed(() => LinksAtoms.toastMessages(linkToasts.value, i18n));
const dismiss = (id: string) => LinksAtoms.dismissToast(registry, id);
const undoDone = AtomVue.useAtomSet(() => LinksAtoms.undoDone);
const undo = (toastId: string) => {
  const id = LinksAtoms.undoTarget(toastId);
  if (id !== undefined) undoDone(id);
};

const tagTo = (tag: string) => ({ name: "links", query: { tag } });
const spaceTo = (space: string) => ({ name: "links", query: { space } });
</script>

<template>
  <section class="flex flex-col gap-6" data-slot="today">
    <PageHeader :title="greeting" :subtitle="subtitle" :phone-title="i18n.t('links.today.title')">
      <template #subtitle>
        <Transition name="count-roll" mode="out-in">
          <span :key="subtitle" class="inline-block">{{ subtitle }}</span>
        </Transition>
      </template>
    </PageHeader>

    <div v-if="loading" aria-busy="true" data-state="loading">
      <ul class="flex flex-col">
        <MediaRowSkeleton v-for="n in TodayView.maxPicks" :key="n" as="li" tags :index="n" />
      </ul>
    </div>
    <div v-else-if="view.state === 'loading'" aria-busy="true" />
    <ErrorState
      v-else-if="view.state === 'error'"
      :title="i18n.t('links.today.loadFailed')"
      @retry="retry"
    />
    <EmptyState
      v-else-if="view.state === 'empty'"
      :title="i18n.t('links.today.empty.title')"
      :description="i18n.t('links.today.empty.description')"
      data-slot="today-empty"
    >
      <template #icon><Sun /></template>
      <template #action>
        <Button as-child>
          <RouterLink :to="{ name: 'links' }">{{ i18n.t("links.openInbox") }}</RouterLink>
        </Button>
      </template>
    </EmptyState>
    <template v-else>
      <p v-if="failed" role="alert" class="text-meta text-destructive">
        {{ i18n.t("links.failed") }}
      </p>
      <ul
        class="flex flex-col"
        :class="revealed && 'content-in'"
        :aria-label="i18n.t('links.today.picks')"
        data-slot="today-picks"
      >
        <LinkRow
          v-for="link in links"
          :key="link.id"
          :link="link"
          :selected="link.id === selectedId"
          :class="sunk.has(link.id) && 'well-settle'"
          :device="deviceName(link)"
          :now="view.state === 'picks' ? view.now : DateTime.nowUnsafe()"
          :tag-to="tagTo"
          :space-to="spaceTo"
          @select="selectedId = link.id"
        />
      </ul>
      <p
        v-if="TodayView.allRead(links)"
        class="text-body text-muted-foreground"
        data-slot="today-finished"
      >
        {{ i18n.t("links.today.finished") }}
      </p>
      <p
        class="hidden flex-wrap items-center gap-x-4 gap-y-2 text-meta text-muted-foreground sm:flex"
      >
        <span class="flex items-center gap-1"
          ><Kbd>↑</Kbd><Kbd>↓</Kbd> {{ i18n.t("links.keys.select") }}</span
        >
        <span class="flex items-center gap-1"><Kbd>↵</Kbd> {{ i18n.t("links.keys.open") }}</span>
        <span class="flex items-center gap-1"><Kbd>E</Kbd> {{ i18n.t("links.keys.done") }}</span>
      </p>
    </template>

    <ClaudeCard />
    <Toaster :toasts="toasts" @dismiss="dismiss" @action="undo" />
  </section>
</template>

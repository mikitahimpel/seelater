<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import * as AtomVue from "@effect/atom-vue";
import * as ApiAtoms from "@seelater/web-api-client/api-atoms";
import { CloudOff } from "@lucide/vue";
import StartSavingCard from "@seelater/web-settings/start-saving-card";
import ActionBar from "@seelater/web-ui/action-bar";
import Button from "@seelater/web-ui/button";
import CompactRowLabel from "@seelater/web-ui/compact-row-label";
import * as CompactRowLeave from "@seelater/web-ui/compact-row-leave";
import CompactRowSkeleton from "@seelater/web-ui/compact-row-skeleton";
import EmptyState from "@seelater/web-ui/empty-state";
import ErrorState from "@seelater/web-ui/error-state";
import GroupHeader from "@seelater/web-ui/group-header";
import Kbd from "@seelater/web-ui/kbd";
import Notice from "@seelater/web-ui/notice";
import PageHeader from "@seelater/web-ui/page-header";
import SearchField from "@seelater/web-ui/search-field";
import ScrollRow from "@seelater/web-ui/scroll-row";
import SegmentedControl from "@seelater/web-ui/segmented-control";
import type { SegmentedControlOption } from "@seelater/web-ui/segmented-control-option";
import Skeleton from "@seelater/web-ui/skeleton";
import StackedIcons from "@seelater/web-ui/stacked-icons";
import ToggleChip from "@seelater/web-ui/toggle-chip";
import Toaster from "@seelater/web-ui/toaster";
import { useDelayedLoading, useRevealed } from "@seelater/web-ui/use-delayed-loading";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import * as Atom from "effect/reactivity/Atom";
import {
  computed,
  nextTick,
  onActivated,
  onBeforeUnmount,
  onDeactivated,
  onMounted,
  ref,
  useTemplateRef,
  watch,
} from "vue";
import { RouterLink } from "vue-router";
import DoneAllDialog from "./done-all-dialog.vue";
import * as LiveRows from "./live-rows.ts";
import OpenTabRow from "./open-tab-row.vue";
import * as OpenTabsAtoms from "./open-tabs-atoms.ts";
import * as OpenTabsKeys from "./open-tabs-keys.ts";
import * as OpenTabsView from "./open-tabs-view.ts";

const i18n = useI18n();

const registry = AtomVue.injectRegistry();
const view = AtomVue.useAtomValue(() => OpenTabsAtoms.view);
const shown = AtomVue.useAtomValue(() => OpenTabsAtoms.sections);
const [query, setQuery] = AtomVue.useAtom(() => OpenTabsAtoms.query);
const [folded, setFolded] = AtomVue.useAtom(() => OpenTabsAtoms.folded);
const [grouping, setGrouping] = AtomVue.useAtom(() => OpenTabsAtoms.grouping);
const [olderOnly, setOlderOnly] = AtomVue.useAtom(() => OpenTabsAtoms.olderOnly);
const closeGroup = AtomVue.useAtomSet(() => OpenTabsAtoms.closeGroup);
const undoSave = AtomVue.useAtomSet(() => OpenTabsAtoms.undoSave);
const groupings = computed((): ReadonlyArray<SegmentedControlOption<OpenTabsAtoms.Grouping>> => [
  { value: "device", label: i18n.t("tabs.groupBy.device") },
  { value: "topic", label: i18n.t("tabs.groupBy.topic") },
]);
const toasts = AtomVue.useAtomValue(() => OpenTabsAtoms.toasts);
const hiddenTabs = AtomVue.useAtomValue(() => OpenTabsAtoms.hidden);
const markDone = AtomVue.useAtomSet(() => OpenTabsAtoms.markDone);
const closeOnDevice = AtomVue.useAtomSet(() => OpenTabsAtoms.closeOnDevice);
const save = AtomVue.useAtomSet(() => OpenTabsAtoms.save);
const copy = AtomVue.useAtomSet(() => OpenTabsAtoms.copy);
const listen = AtomVue.useAtomSet(() => OpenTabsKeys.listen);
const retry = () => registry.refresh(OpenTabsAtoms.tabs);

const dismiss = (id: string) => OpenTabsAtoms.dismissToast(registry, id);
const undo = (id: string) =>
  OpenTabsAtoms.isSaveToast(id) ? undoSave(id) : OpenTabsAtoms.undoClose(registry, id);

const success = <A>(result: AsyncResult.AsyncResult<A, unknown>): A | undefined =>
  AsyncResult.isSuccess(result) ? result.value : undefined;

const all = computed(() => success(view.value));
const skeleton = useDelayedLoading(
  () => all.value === undefined && !AsyncResult.isFailure(view.value),
);
const faded = useRevealed(skeleton);
const skeletonRows = 10;
const sections = computed(() => success(shown.value) ?? []);

const leaving = ref<ReadonlyArray<LiveRows.Leaving>>([]);
const leavingKeys = computed(() => new Set(leaving.value.map((row) => row.tab.key)));
const drawn = computed(() => LiveRows.withLeaving(sections.value, leaving.value));
const list = useTemplateRef<HTMLElement>("list");
const timers = new Set<ReturnType<typeof setTimeout>>();
let filtering = false;
watch([query, grouping, olderOnly], () => (filtering = true), { flush: "sync" });
watch(sections, (now, before) => {
  if (filtering || before === undefined || before.length === 0) {
    filtering = false;
    return;
  }
  const mine = (tab: OpenTabsView.TabRow) =>
    hiddenTabs.value.some((entry) => entry.deviceId === tab.deviceId && entry.url === tab.url);
  const gone = LiveRows.left(before, now).filter(
    (row) => !leavingKeys.value.has(row.tab.key) && !mine(row.tab),
  );
  if (gone.length === 0) return;
  leaving.value = [...leaving.value, ...gone];
  const timer = setTimeout(() => {
    timers.delete(timer);
    const keys = new Set(gone.map((row) => row.tab.key));
    leaving.value = leaving.value.filter((row) => !keys.has(row.tab.key));
  }, CompactRowLeave.leaveMillis);
  timers.add(timer);
});
onBeforeUnmount(() => timers.forEach(clearTimeout));
watch(
  drawn,
  () => {
    const root = list.value;
    if (root === null) return;
    const before = LiveRows.measure(root);
    void nextTick(() => LiveRows.slide(root, before));
  },
  { flush: "pre" },
);
const total = computed(() => (all.value ?? []).reduce((sum, group) => sum + group.tabs.length, 0));
const isOpen = (id: string) => !folded.value.has(id);
const setOpen = (id: string, open: boolean) => {
  dropped.value = true;
  const next = new Set(folded.value);
  if (open) next.delete(id);
  else next.add(id);
  setFolded(next);
};
const rows = computed(() =>
  sections.value.flatMap((section) =>
    isOpen(section.id) ? section.windows.flatMap((part) => part.tabs) : [],
  ),
);
const stale = computed(
  () => sections.value.find((section) => section.kind === "stale")?.tabs ?? [],
);
const staleUnsaved = computed(() => stale.value.filter((tab) => tab.saved === null));

const subtitle = computed(() =>
  all.value === undefined ? "" : OpenTabsView.summary(all.value, i18n),
);

const selected = ref<string | null>(null);
const selectedIndex = computed(() => rows.value.findIndex((tab) => tab.key === selected.value));
const selectedTab = computed(() => rows.value[selectedIndex.value]);
const revealed = ref<string | null>(null);

const rowRefs = new Map<string, InstanceType<typeof OpenTabRow>>();
const setRowRef = (key: string, row: unknown) => {
  if (row === null) rowRefs.delete(key);
  else rowRefs.set(key, row as InstanceType<typeof OpenTabRow>);
};

const select = (key: string | undefined) => {
  if (key === undefined) return;
  selected.value = key;
  void nextTick(() => rowRefs.get(key)?.focus());
};

const move = (delta: 1 | -1) => {
  const index = selectedIndex.value;
  const next =
    index === -1
      ? delta === 1
        ? 0
        : rows.value.length - 1
      : Math.min(Math.max(index + delta, 0), rows.value.length - 1);
  select(rows.value[next]?.key);
};

const act = (tab: OpenTabsView.TabRow, action: (tab: OpenTabsView.TabRow) => void) => {
  if (tab.key === selected.value) {
    const index = selectedIndex.value;
    const next = rows.value[index + 1] ?? rows.value[index - 1];
    if (next === undefined) selected.value = null;
    else select(next.key);
  }
  if (tab.key === revealed.value) revealed.value = null;
  action(tab);
};

const picking = ref(false);
const picked = ref<ReadonlySet<string>>(new Set());
const pickedTabs = computed(() => rows.value.filter((tab) => picked.value.has(tab.key)));
const dropped = ref(false);
watch([grouping, olderOnly], () => (dropped.value = true));
const toggle = (key: string) => {
  const next = new Set(picked.value);
  if (!next.delete(key)) next.add(key);
  picked.value = next;
};
const pick = (key: string) => {
  picking.value = true;
  revealed.value = null;
  toggle(key);
};
const startPicking = () => {
  picking.value = true;
  revealed.value = null;
};
const stopPicking = () => {
  picking.value = false;
  picked.value = new Set();
};
const hold = (key: string) => {
  if (picking.value) return;
  picking.value = true;
  revealed.value = null;
  picked.value = new Set([key]);
};
const savePicked = () => {
  save(pickedTabs.value);
  stopPicking();
};
watch(rows, (now) => {
  if (picked.value.size === 0) return;
  const keys = new Set(now.map((tab) => tab.key));
  const kept = [...picked.value].filter((key) => keys.has(key));
  if (kept.length !== picked.value.size) picked.value = new Set(kept);
});

const confirming = ref(false);
const doneStale = () => {
  const tabs = stale.value;
  if (tabs.some((tab) => tab.key === selected.value)) selected.value = null;
  for (const tab of tabs) markDone(tab);
  confirming.value = false;
};

const sectionOfSelected = computed(() =>
  sections.value.find((section) => section.tabs.some((tab) => tab.key === selected.value)),
);

const run = (command: OpenTabsKeys.Command) => {
  if (command === "up") return move(-1);
  if (command === "down") return move(1);
  const tab = selectedTab.value;
  if (tab === undefined) return;
  if (command === "closeGroup") {
    const section = sectionOfSelected.value;
    return section === undefined ? undefined : closeGroup(section.tabs);
  }
  if (command === "pick") return pick(tab.key);
  if (command === "save") return save([tab]);
  if (command === "copy") return copy(tab.url);
  if (tab.silent) return;
  if (command === "done") return act(tab, markDone);
  if (tab.controlled) act(tab, closeOnDevice);
};

// The shell keeps this page alive while another page shows. Keys reach it only while it shows,
// and when it shows again it asks again for stale tabs, as a fresh mount would.
const keys = { enabled: () => !confirming.value, run };
onMounted(() => listen(keys));
onActivated(() => {
  listen(keys);
  ApiAtoms.prefetch(registry, [OpenTabsAtoms.tabs]);
});
onDeactivated(() => listen(Atom.Interrupt));
</script>

<template>
  <section class="flex flex-col gap-6">
    <PageHeader :title="i18n.t('tabs.title')" :subtitle="subtitle">
      <template #actions>
        <Button as-child variant="primary" class="max-sm:w-full">
          <RouterLink :to="{ name: 'settings-devices' }">{{ i18n.t("tabs.addDevice") }}</RouterLink>
        </Button>
      </template>
    </PageHeader>

    <div v-if="skeleton" data-state="loading" class="flex flex-col gap-6" aria-busy="true">
      <div class="flex items-center gap-2">
        <Skeleton shape="chip" class="w-auto min-w-0 flex-1 sm:w-72 sm:flex-none" />
        <Skeleton shape="chip" class="ml-auto" />
      </div>
      <div class="flex items-center gap-2">
        <Skeleton shape="chip" class="w-40" />
        <Skeleton shape="chip" class="w-44" />
      </div>
      <section class="flex flex-col gap-2">
        <GroupHeader placeholder collapsible />
        <ul class="flex flex-col">
          <CompactRowSkeleton v-for="i in skeletonRows" :key="i" as="li" :index="i" />
        </ul>
      </section>
    </div>
    <ErrorState
      v-else-if="all === undefined && AsyncResult.isFailure(view)"
      :title="i18n.t('tabs.loadFailed')"
      @retry="retry"
    />
    <div v-else-if="all === undefined" aria-busy="true" />
    <StartSavingCard v-else-if="all.length === 0" scenario="tabs" data-state="empty" />
    <template v-else>
      <div class="flex items-center gap-2" data-slot="open-tabs-toolbar">
        <SearchField
          size="sm"
          class="min-w-0 flex-1 sm:w-72 sm:flex-none"
          :model-value="query"
          v-bind="{ placeholder: i18n.t('tabs.filter'), 'aria-label': i18n.t('tabs.filter') }"
          @update:model-value="setQuery"
        />
        <ActionBar v-if="picking" :label="i18n.t('tabs.picked.label')" class="ml-auto">
          <span class="text-meta text-muted-foreground tabular-nums" data-slot="picked-count">
            {{ i18n.t("tabs.picked.count", { count: picked.size }) }}
          </span>
          <Button as-child variant="secondary" size="sm">
            <button
              type="button"
              data-action="save-picked"
              :disabled="pickedTabs.every((tab) => tab.saved !== null)"
              @click="savePicked"
            >
              {{ i18n.t("tabs.saveToSeeLater") }}
            </button>
          </Button>
          <Button as-child variant="ghost" size="sm">
            <button type="button" data-action="done-picking" @click="stopPicking">
              {{ i18n.t("tabs.donePicking") }}
            </button>
          </Button>
        </ActionBar>
        <Button v-else-if="rows.length > 0" as-child variant="ghost" size="sm" class="ml-auto">
          <button type="button" data-action="pick" @click="startPicking">
            {{ i18n.t("tabs.pick") }}
          </button>
        </Button>
      </div>

      <ScrollRow v-bind="{ role: 'group', 'aria-label': i18n.t('tabs.view') }">
        <SegmentedControl
          :model-value="grouping"
          size="sm"
          :label="i18n.t('tabs.groupBy')"
          :options="groupings"
          @update:model-value="setGrouping"
        />
        <ToggleChip :pressed="olderOnly" data-filter="older" @update:pressed="setOlderOnly">
          {{ i18n.t("tabs.olderOnly") }}
        </ToggleChip>
      </ScrollRow>

      <EmptyState
        v-if="sections.length === 0"
        data-state="empty"
        :title="
          i18n.t(
            query.trim() === '' && total === 0
              ? 'tabs.empty.none.title'
              : 'tabs.empty.filtered.title',
          )
        "
        :description="
          i18n.t(
            query.trim() === '' && total === 0
              ? 'tabs.empty.none.description'
              : 'tabs.empty.filtered.description',
          )
        "
      >
        <template v-if="query.trim() !== ''" #action>
          <Button as-child>
            <button type="button" data-action="clear-filter" @click="setQuery('')">
              {{ i18n.t("tabs.clearFilter") }}
            </button>
          </Button>
        </template>
      </EmptyState>
      <div v-else ref="list" class="flex flex-col gap-8">
        <section
          v-for="section in drawn"
          :key="section.id"
          :data-section="section.id"
          :data-kind="section.kind"
          class="flex flex-col gap-2"
        >
          <GroupHeader
            collapsible
            sticky
            :title="section.title"
            :count="section.count"
            :meta="section.note"
            :open="isOpen(section.id)"
            @update:open="(open) => setOpen(section.id, open)"
          >
            <template v-if="section.kind === 'topic' || section.kind === 'other'" #leading>
              <StackedIcons :urls="section.tabs.map((tab) => tab.url)" />
            </template>
            <template v-if="section.kind === 'topic' || section.kind === 'other'" #actions>
              <Button
                v-if="section.tabs.some((tab) => tab.saved === null)"
                as-child
                variant="ghost"
                size="sm"
              >
                <button type="button" data-action="save-group" @click="save(section.tabs)">
                  {{ i18n.t("tabs.saveAll") }}
                </button>
              </Button>
              <Button
                v-if="OpenTabsView.closable(section.tabs).length > 0"
                as-child
                variant="ghost"
                size="sm"
              >
                <button type="button" data-action="close-group" @click="closeGroup(section.tabs)">
                  {{ i18n.t("tabs.closeAll") }}
                </button>
              </Button>
            </template>
            <template v-else-if="section.kind === 'stale'" #actions>
              <Button v-if="staleUnsaved.length > 0" as-child variant="ghost" size="sm">
                <button type="button" data-action="save-stale" @click="save(stale)">
                  {{ i18n.t("tabs.saveAll") }}
                </button>
              </Button>
              <Button as-child variant="ghost" size="sm">
                <button type="button" data-action="done-all" @click="confirming = true">
                  {{ i18n.t("tabs.doneAll", { count: section.tabs.length }) }}
                </button>
              </Button>
            </template>
          </GroupHeader>
          <Notice v-if="section.banner !== null && isOpen(section.id)" data-slot="silent-device">
            <template #icon><CloudOff /></template>
            {{ section.banner }}
            <template #action>
              <Button as-child variant="ghost" size="sm">
                <RouterLink
                  :to="{ name: 'settings-devices', query: { guide: 'extension' } }"
                  data-action="reconnect"
                  >{{ i18n.t("tabs.reconnect") }}</RouterLink
                >
              </Button>
            </template>
          </Notice>
          <ul
            v-if="isOpen(section.id)"
            :class="['flex flex-col', dropped && 'list-drop', faded && 'content-in']"
          >
            <template v-for="part in section.windows" :key="part.id">
              <CompactRowLabel
                v-if="part.labeled"
                as="li"
                :title="part.title"
                :count="part.count"
                :data-window="part.id"
              />
              <OpenTabRow
                v-for="tab in part.tabs"
                :key="tab.key"
                :ref="(row) => setRowRef(tab.key, row)"
                :tab="tab"
                :leaving="leavingKeys.has(tab.key)"
                :selected="tab.key === selected"
                :revealed="tab.key === revealed"
                :picking="picking"
                :picked="picked.has(tab.key)"
                :show-device="section.kind === 'stale'"
                @select="selected = tab.key"
                @reveal="(out) => (revealed = out ? tab.key : null)"
                @hold="hold(tab.key)"
                @pick="pick(tab.key)"
                @save="save([tab])"
                @copy="copy(tab.url)"
                @done="act(tab, markDone)"
                @close="act(tab, closeOnDevice)"
              />
            </template>
          </ul>
        </section>
      </div>

      <footer
        class="hidden flex-wrap gap-x-4 gap-y-2 text-meta text-muted-foreground sm:flex"
        :aria-label="i18n.t('tabs.shortcuts')"
      >
        <span class="flex items-center gap-1"
          ><Kbd>↑</Kbd><Kbd>↓</Kbd> {{ i18n.t("tabs.keys.select") }}</span
        >
        <span class="flex items-center gap-1"><Kbd>↵</Kbd> {{ i18n.t("tabs.keys.open") }}</span>
        <span class="flex items-center gap-1"><Kbd>S</Kbd> {{ i18n.t("tabs.keys.save") }}</span>
        <span class="flex items-center gap-1"><Kbd>C</Kbd> {{ i18n.t("tabs.keys.copy") }}</span>
        <span class="flex items-center gap-1"><Kbd>X</Kbd> {{ i18n.t("tabs.keys.pick") }}</span>
        <span class="flex items-center gap-1"><Kbd>E</Kbd> {{ i18n.t("tabs.keys.done") }}</span>
        <span class="flex items-center gap-1"><Kbd>W</Kbd> {{ i18n.t("tabs.keys.close") }}</span>
        <span class="flex items-center gap-1"
          ><Kbd>⇧</Kbd><Kbd>W</Kbd> {{ i18n.t("tabs.keys.closeGroup") }}</span
        >
      </footer>
    </template>

    <DoneAllDialog
      :open="confirming"
      :count="stale.length"
      @confirm="doneStale"
      @cancel="confirming = false"
    />
    <Toaster :toasts="toasts" @dismiss="dismiss" @action="undo" />
  </section>
</template>

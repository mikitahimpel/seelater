<script setup lang="ts">
import type * as OpenNow from "./open-now.ts";
import type * as Space from "@seelater/contracts-domain/space";
import * as PopupLink from "./popup-link.ts";
import type * as PopupView from "./popup-view.ts";
import { computed, nextTick, onBeforeUnmount, onMounted, reactive, ref, watch } from "vue";
import markUrl from "@seelater/ext-look/seelater-mark-sm.svg";
import CoverFrame from "./cover-frame.vue";
import * as CoverLayout from "./cover-layout.ts";
import WellCover from "./well-cover.vue";
import Skeleton from "@seelater/ext-look/skeleton.vue";
import { reveal } from "@seelater/ext-look/image-reveal";
import WellTick from "./well-tick.vue";
import type * as PopupActions from "./popup-actions.ts";

const props = defineProps<{ actions: PopupActions.Actions }>();

const page = ref<PopupView.Page | null>(null);
const view = ref<PopupView.View | null>(null);
const saved = ref<PopupLink.PopupLink | null>(null);
const recent = ref<ReadonlyArray<PopupLink.PopupLink>>([]);
const busy = ref(false);
const error = ref<string | null>(null);
const tagging = ref(false);
const query = ref("");
const spaces = ref<ReadonlyArray<Space.Space>>([]);
const chosenSpace = ref("");
const tabCount = ref(0);
const claudeAddress = ref<string | null>(null);
const copied = ref(false);
const sinking = ref(false);
const copiedHoldMillis = 1400;
const sinkMillis = 600;
const groups = ref<ReadonlyArray<OpenNow.Group>>([]);
const showingTabs = ref(false);
const closing = ref<string | null>(null);
const groupBusy = ref<string | null>(null);
const picks = ref(0);
const savingAll = ref(false);
const savedAll = ref<{ total: number; ids: ReadonlyArray<PopupLink.PopupLink["id"]> } | null>(null);
const hits = ref<ReadonlyArray<PopupLink.PopupLink> | null>(null);
const undoWindowMillis = 8000;
const searchDelayMillis = 250;
let undoTimer: ReturnType<typeof setTimeout> | undefined;
let searchTimer: ReturnType<typeof setTimeout> | undefined;
let searchRound = 0;
const now = Date.now();

const connection = computed(() => view.value?.connection ?? null);
const paired = computed(() => connection.value !== null && connection.value._tag !== "NotPaired");
const rejected = computed(
  () => connection.value?._tag === "NotPaired" && connection.value.rejected,
);
const webOrigin = computed(() =>
  connection.value === null || connection.value._tag === "NotPaired"
    ? null
    : connection.value.webOrigin,
);
const status = computed(() => {
  switch (connection.value?._tag) {
    case "Connected":
      return { tone: "ok", text: connection.value.deviceName ?? "Connected" };
    case "Unreachable":
      return { tone: "warn", text: "Can't reach SeeLater" };
    case "NotPaired":
      return { tone: "off", text: "Not connected" };
    default:
      return null;
  }
});

const broken = reactive(new Set<string>());
const usable = (url: string | null | undefined) =>
  url !== null && url !== undefined && !broken.has(url) ? url : null;

const primary = ref<HTMLButtonElement | null>(null);
const field = ref<HTMLInputElement | null>(null);
const keep = ref<HTMLButtonElement | null>(null);
const focusNext = async () => {
  await nextTick();
  (saved.value === null ? primary.value : field.value)?.focus();
};

const createdHere = ref<PopupLink.PopupLink["id"] | null>(null);
const confirming = ref(false);

const replace = (link: PopupLink.PopupLink) => {
  if (saved.value?.id === link.id) saved.value = link;
  recent.value = recent.value.map((it) => (it.id === link.id ? link : it));
};

const follow = async (link: PopupLink.PopupLink) => {
  if (link.enriched) return;
  tagging.value = true;
  try {
    await props.actions.watch(link.id, replace);
  } finally {
    tagging.value = false;
  }
};

onMounted(async () => {
  const loading = props.actions.load();
  page.value = await props.actions.page();
  const loaded = await loading;
  view.value = loaded;
  saved.value = loaded.saved;
  recent.value = loaded.recent;
  spaces.value = loaded.spaces;
  chosenSpace.value = loaded.pageSpace?.name ?? "";
  tabCount.value = loaded.tabCount;
  groups.value = await props.actions.openNow();
  claudeAddress.value = loaded.claudeAddress;
  picks.value = loaded.picks;
  void focusNext();
  if (loaded.saved !== null) void follow(loaded.saved);
  void props.actions.catchUp(
    loaded.recent.filter((link) => link.id !== loaded.saved?.id),
    replace,
  );
});

const save = async () => {
  busy.value = true;
  error.value = null;
  try {
    const result = await props.actions.save(
      spaces.value.find((space) => space.name === chosenSpace.value) ?? null,
    );
    if (result._tag === "Failed") {
      error.value = result.message;
      return;
    }
    saved.value = result.link;
    sinking.value = true;
    setTimeout(() => (sinking.value = false), sinkMillis);
    createdHere.value = result.created ? result.link.id : null;
    recent.value = [result.link, ...recent.value.filter((it) => it.id !== result.link.id)].slice(
      0,
      Math.max(recent.value.length, 1),
    );
    void follow(result.link);
  } finally {
    busy.value = false;
    void focusNext();
  }
};

const askToRemove = async () => {
  confirming.value = true;
  await nextTick();
  keep.value?.focus();
};
const keepIt = () => {
  confirming.value = false;
  void focusNext();
};

const remove = async () => {
  const link = saved.value;
  if (link === null) return;
  busy.value = true;
  error.value = null;
  try {
    const result = await props.actions.undo(link.id);
    if (result._tag === "Failed") {
      error.value = result.message;
      return;
    }
    saved.value = null;
    createdHere.value = null;
    recent.value = recent.value.filter((it) => it.id !== link.id);
  } finally {
    busy.value = false;
    confirming.value = false;
    void focusNext();
  }
};

const copyConnector = async () => {
  const address = claudeAddress.value;
  if (address === null) return;
  if (!(await props.actions.copyConnector(address))) {
    error.value = "Could not copy the address.";
    return;
  }
  copied.value = true;
  setTimeout(() => (claudeAddress.value = null), copiedHoldMillis);
};

const openGuide = () => {
  if (webOrigin.value !== null) void props.actions.openGuide(webOrigin.value);
};

const mark = async (status: "done" | "seen") => {
  const link = saved.value;
  if (link === null) return;
  busy.value = true;
  error.value = null;
  try {
    const result = await props.actions.setStatus(link.id, status);
    if (result._tag === "Failed") {
      error.value = result.message;
      return;
    }
    replace(result.link);
  } finally {
    busy.value = false;
  }
};

const saveAllTabs = async () => {
  savingAll.value = true;
  error.value = null;
  try {
    const result = await props.actions.saveAllTabs();
    if (result.problem !== null && result.total > 0 && result.created.length === 0) {
      error.value = "Could not save the tabs. Try again.";
      return;
    }
    savedAll.value = { total: result.total, ids: result.created };
    clearTimeout(undoTimer);
    undoTimer = setTimeout(() => (savedAll.value = null), undoWindowMillis);
  } finally {
    savingAll.value = false;
  }
};

const undoSaveAll = async () => {
  const current = savedAll.value;
  if (current === null) return;
  clearTimeout(undoTimer);
  savedAll.value = null;
  const ok = await props.actions.undoSaveAll(current.ids);
  if (!ok) error.value = "Could not undo every link. Try again.";
};

watch(query, (text) => {
  clearTimeout(searchTimer);
  const round = ++searchRound;
  if (text.trim() === "") {
    hits.value = null;
    return;
  }
  searchTimer = setTimeout(async () => {
    const found = await props.actions.searchStore(text);
    if (round === searchRound) hits.value = found;
  }, searchDelayMillis);
});

onBeforeUnmount(() => {
  clearTimeout(undoTimer);
  clearTimeout(searchTimer);
});

const shown = computed(() => hits.value ?? recent.value);
const showingHits = computed(() => hits.value !== null);
const openToday = () => {
  if (webOrigin.value !== null) void props.actions.openToday(webOrigin.value);
};

const openCount = computed(() => groups.value.reduce((sum, group) => sum + group.tabs.length, 0));

const refreshGroups = async () => {
  const next = await props.actions.openNow();
  groups.value = next;
  tabCount.value = next.reduce((sum, group) => sum + group.tabs.length, 0);
  if (next.length === 0) showingTabs.value = false;
};

const closeGroup = async (group: OpenNow.Group) => {
  groupBusy.value = group.key;
  try {
    await props.actions.closeGroup(group.tabs.map((tab) => tab.id));
    await refreshGroups();
  } finally {
    groupBusy.value = null;
    closing.value = null;
  }
};

const saveGroup = async (group: OpenNow.Group) => {
  groupBusy.value = group.key;
  error.value = null;
  try {
    const result = await props.actions.saveGroup(group.tabs.map((tab) => tab.id));
    if (result.problem !== null && result.urls.length === 0) {
      error.value = "Could not save these tabs. Try again.";
    }
    await refreshGroups();
  } finally {
    groupBusy.value = null;
  }
};

const ignoreRepeat = (event: KeyboardEvent) => {
  if (event.repeat) event.preventDefault();
};
const search = () => {
  if (webOrigin.value !== null) void props.actions.search(webOrigin.value, query.value);
};
const openSeeLater = () => {
  if (webOrigin.value !== null) void props.actions.openSeeLater(webOrigin.value);
};
</script>

<template>
  <main class="popup">
    <header class="bar">
      <span class="brand">
        <img :src="markUrl" alt="" width="20" height="20" />
        <span>SeeLater</span>
      </span>
      <span v-if="status" class="status" role="status">
        <span :class="['dot', status.tone]" aria-hidden="true" />
        <span class="status-text">{{ status.text }}</span>
      </span>
    </header>

    <section class="card" aria-label="This page">
      <div v-if="page" class="row">
        <CoverFrame
          v-if="saved && CoverLayout.source(saved.cover, saved.imageUrl, 'card') !== null"
          frame="card"
          :host="page.host"
          :cover="saved.cover"
          :image-url="saved.imageUrl"
        />
        <span v-else class="thumb">
          <img
            v-if="usable(page.favIconUrl)"
            class="thumb-icon"
            :src="usable(page.favIconUrl) ?? undefined"
            alt=""
            referrerpolicy="no-referrer"
            @error="broken.add(page.favIconUrl ?? '')"
          />
          <WellCover v-else :host="page.host" />
        </span>
        <span class="row-text">
          <span class="row-title">{{ page.title }}</span>
          <span class="meta">{{ page.host || "Not a web page" }}</span>
        </span>
      </div>

      <ul v-if="saved && saved.tags.length > 0" class="tags" aria-label="Tags">
        <li v-for="tag in saved.tags" :key="tag" class="tag">{{ tag }}</li>
      </ul>
      <p v-else-if="saved && tagging" class="meta" role="status">Tagging…</p>

      <template v-if="view === null">
        <button class="button tactile-primary wide" type="button" disabled>Save</button>
      </template>
      <template v-else-if="!paired">
        <p v-if="rejected" class="meta">
          SeeLater no longer accepts this browser. Reconnect to keep saving pages and sending its
          tabs.
        </p>
        <p v-else class="meta">
          Connect this browser to save pages and see your recent links here.
        </p>
        <button
          ref="primary"
          class="button tactile-primary wide"
          type="button"
          @click="props.actions.connect()"
        >
          {{ rejected ? "Reconnect" : "Connect this browser" }}
        </button>
      </template>
      <div v-else-if="saved && confirming" class="saved-row" role="group" aria-labelledby="ask">
        <span id="ask" class="saved">Remove from SeeLater?</span>
        <span class="choices">
          <button ref="keep" class="button tactile-raised" type="button" @click="keepIt">
            Keep
          </button>
          <button
            class="button tactile-raised danger"
            type="button"
            :disabled="busy"
            name="confirm-remove"
            @click="remove"
          >
            Remove
          </button>
        </span>
      </div>
      <div v-else-if="saved" class="saved-row">
        <span class="saved" role="status">
          <WellTick :lit="saved.status === 'done'" :sink="sinking" />
          {{ saved.status === "done" ? "Done" : "Saved" }}
          <span class="meta-inline">{{ PopupLink.age(saved.savedAt, now) }}</span>
        </span>
        <span class="choices">
          <button
            v-if="saved.status === 'done'"
            class="button tactile-raised"
            type="button"
            :disabled="busy"
            name="reopen"
            @click="mark('seen')"
          >
            Reopen
          </button>
          <button
            v-else
            class="button tactile-raised"
            type="button"
            :disabled="busy"
            name="done"
            @click="mark('done')"
          >
            Done
          </button>
          <button
            v-if="saved.id === createdHere"
            class="button tactile-raised"
            type="button"
            :disabled="busy"
            name="undo"
            @click="remove"
          >
            Undo
          </button>
          <button
            v-else
            class="button tactile-raised"
            type="button"
            :disabled="busy"
            name="remove"
            @click="askToRemove"
          >
            Remove
          </button>
        </span>
      </div>
      <template v-else>
        <div class="save-row">
          <button
            ref="primary"
            class="button tactile-primary grow"
            type="button"
            :disabled="busy || !page?.savable"
            @click="save"
          >
            {{ busy ? "Saving…" : "Save" }}
          </button>
          <label v-if="spaces.length > 0" class="space">
            <span class="visually-hidden">Space</span>
            <select v-model="chosenSpace" class="field tactile-raised" name="space">
              <option value="">No space</option>
              <option v-for="space in spaces" :key="space.name" :value="space.name">
                {{ space.name }}
              </option>
            </select>
          </label>
        </div>
        <p v-if="page && !page.savable" class="meta">Only http(s) pages can be saved.</p>
      </template>
      <p v-if="error" class="error" role="alert">{{ error }}</p>
    </section>

    <section v-if="paired && tabCount > 1" class="all" aria-label="All tabs">
      <template v-if="savedAll">
        <span class="saved" role="status">
          <WellTick lit sink />
          Saved {{ savedAll.total }} tabs
        </span>
        <button
          class="button tactile-raised undo-all"
          type="button"
          name="undo-all"
          @click="undoSaveAll"
        >
          Undo
          <span class="countdown" aria-hidden="true" />
        </button>
      </template>
      <button
        v-else
        class="button tactile-raised wide"
        type="button"
        name="save-all"
        :disabled="savingAll"
        @click="saveAllTabs"
      >
        {{ savingAll ? "Saving…" : `Save all tabs (${tabCount})` }}
      </button>
    </section>

    <button v-if="paired && picks > 0" class="today" type="button" name="today" @click="openToday">
      <span>{{ picks === 1 ? "1 pick today" : `${picks} picks today` }}</span>
      <span aria-hidden="true">›</span>
    </button>

    <form v-if="webOrigin" class="tools" role="search" @submit.prevent="search">
      <input
        ref="field"
        v-model="query"
        class="field tactile-sunken"
        type="search"
        placeholder="Search SeeLater"
        aria-label="Search SeeLater"
        autocomplete="off"
        @keydown.enter="ignoreRepeat"
      />
      <button class="button tactile-raised" type="button" @click="openSeeLater">
        Open SeeLater
      </button>
    </form>

    <section
      v-if="showingTabs && groups.length > 0"
      class="recent-section"
      aria-labelledby="tabs-title"
    >
      <div class="group-header">
        <h2 id="tabs-title">Open now</h2>
        <span class="rule" aria-hidden="true" />
        <button class="switch" type="button" name="show-recent" @click="showingTabs = false">
          Recent
        </button>
      </div>
      <ul class="recent">
        <li v-for="group in groups" :key="group.key" class="group row">
          <span class="stack" aria-hidden="true">
            <span v-for="tab in group.tabs.slice(0, 3)" :key="tab.id" class="stack-icon">
              <img
                v-if="usable(tab.favIconUrl)"
                :src="usable(tab.favIconUrl) ?? undefined"
                alt=""
                width="16"
                height="16"
                referrerpolicy="no-referrer"
                @error="broken.add(tab.favIconUrl ?? '')"
              />
            </span>
          </span>
          <span class="row-text">
            <span class="row-title one-line">{{ group.label }}</span>
            <span class="meta">{{
              group.tabs.length === 1 ? "1 tab" : `${group.tabs.length} tabs`
            }}</span>
          </span>
          <span v-if="closing === group.key" class="choices" role="group">
            <button class="button small tactile-raised" type="button" @click="closing = null">
              Keep
            </button>
            <button
              class="button small tactile-raised danger"
              type="button"
              name="confirm-close-group"
              :disabled="groupBusy === group.key"
              @click="closeGroup(group)"
            >
              Close {{ group.tabs.length }}
            </button>
          </span>
          <span v-else class="choices">
            <button
              class="button small tactile-raised"
              type="button"
              name="save-group"
              :disabled="groupBusy === group.key"
              @click="saveGroup(group)"
            >
              Save
            </button>
            <button
              class="button small tactile-raised"
              type="button"
              name="close-group"
              :disabled="groupBusy === group.key"
              @click="closing = group.key"
            >
              Close
            </button>
          </span>
        </li>
      </ul>
    </section>

    <section
      v-else-if="view === null"
      class="recent-section"
      aria-label="Recent"
      aria-busy="true"
      v-bind="{ 'data-state': 'loading' }"
    >
      <div class="group-header">
        <h2 aria-hidden="true"><Skeleton width="56px" /></h2>
        <span class="rule" aria-hidden="true" />
      </div>
      <ul class="recent">
        <li v-for="n in 4" :key="n">
          <span class="row link">
            <Skeleton shape="tile" :size="44" radius="22%" />
            <span class="row-text">
              <Skeleton lane="title" :index="n" />
              <Skeleton lane="meta" :index="n" />
            </span>
          </span>
        </li>
      </ul>
    </section>

    <section v-else-if="shown.length > 0" class="recent-section" aria-labelledby="recent-title">
      <div class="group-header">
        <h2 id="recent-title">{{ showingHits ? "Results" : "Recent" }}</h2>
        <span class="rule" aria-hidden="true" />
        <button
          v-if="!showingHits && groups.length > 0"
          class="switch"
          type="button"
          name="show-open"
          @click="showingTabs = true"
        >
          Open now ({{ openCount }})
        </button>
      </div>
      <ul class="recent content-in">
        <li v-for="link in shown" :key="link.id">
          <a
            v-if="link.post?.state === 'available'"
            class="row link post"
            :href="link.url"
            @click.prevent="props.actions.openLink(link)"
          >
            <span class="thumb small">
              <img
                v-if="usable(link.post.previewUrl)"
                class="thumb-image image-in"
                @load="reveal"
                :src="usable(link.post.previewUrl) ?? undefined"
                alt=""
                loading="lazy"
                referrerpolicy="no-referrer"
                @error="broken.add(link.post.previewUrl ?? '')"
              />
              <WellCover v-else :host="link.host" />
              <span
                v-if="link.post.video && usable(link.post.previewUrl)"
                class="play"
                aria-hidden="true"
              />
            </span>
            <span class="row-text">
              <span class="meta byline">
                <span class="author">
                  <img
                    v-if="usable(link.post.avatarUrl)"
                    class="avatar image-in"
                    @load="reveal"
                    :src="usable(link.post.avatarUrl) ?? undefined"
                    alt=""
                    width="16"
                    height="16"
                    loading="lazy"
                    referrerpolicy="no-referrer"
                    @error="broken.add(link.post.avatarUrl ?? '')"
                  />
                  <span class="name">{{ link.post.name }}</span>
                  <svg
                    v-if="link.post.verified"
                    class="verified"
                    viewBox="0 0 16 16"
                    width="14"
                    height="14"
                    role="img"
                    aria-label="Verified"
                  >
                    <circle cx="8" cy="8" r="7" fill="currentColor" />
                    <path
                      d="M5 8.2l2 2 4-4.2"
                      fill="none"
                      stroke="var(--background)"
                      stroke-width="1.6"
                      stroke-linecap="round"
                      stroke-linejoin="round"
                    />
                  </svg>
                  <span class="handle">@{{ link.post.handle }}</span>
                </span>
                <span>{{ PopupLink.age(link.savedAt, now) }}</span>
              </span>
              <span class="post-text">{{ link.post.text }}</span>
            </span>
          </a>
          <a v-else class="row link" :href="link.url" @click.prevent="props.actions.openLink(link)">
            <CoverFrame
              frame="thumbnail"
              :host="link.host"
              :cover="link.cover"
              :image-url="link.imageUrl"
            />
            <span class="row-text">
              <span class="row-title one-line">{{ link.title }}</span>
              <span class="meta">
                <span class="host">{{ link.host }}</span>
                <span
                  v-if="
                    link.post?.state === 'unavailable' && link.title !== PopupLink.unavailableTitle
                  "
                  class="unavailable"
                  >{{ PopupLink.unavailableTitle }}</span
                >
                <span>{{ PopupLink.age(link.savedAt, now) }}</span>
              </span>
            </span>
          </a>
        </li>
      </ul>
    </section>
    <p v-if="showingHits && shown.length === 0" class="meta empty">No matches.</p>
    <p
      v-else-if="connection?._tag === 'Connected' && recent.length === 0 && !showingHits"
      class="meta empty"
    >
      Nothing saved yet.
    </p>

    <section v-if="paired && claudeAddress" class="claude" aria-label="Use with Claude">
      <span class="row-text">
        <span class="row-title one-line">Use SeeLater with Claude</span>
        <span class="meta"
          ><span class="host">{{ claudeAddress }}</span></span
        >
      </span>
      <span class="choices">
        <button class="button small tactile-raised" type="button" name="guide" @click="openGuide">
          Guide
        </button>
        <button
          class="button small tactile-raised"
          type="button"
          name="copy-connector"
          :disabled="copied"
          @click="copyConnector"
        >
          {{ copied ? "Copied" : "Copy" }}
        </button>
      </span>
    </section>
  </main>
</template>

<style src="@seelater/ext-look/tokens.css"></style>

<style scoped>
.popup {
  box-sizing: border-box;
  display: flex;
  max-height: 600px;
  flex-direction: column;
  gap: 12px;
  width: 380px;
  padding: 12px;
}

.bar {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  min-height: 24px;
  padding-inline: 4px;
}
.brand {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 17px;
  font-weight: 600;
  line-height: 1;
  letter-spacing: -0.05em;
}
.brand img {
  display: block;
}
.status {
  display: flex;
  min-width: 0;
  align-items: center;
  gap: 6px;
  color: var(--muted-foreground);
  font-size: 13px;
}
.status-text {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.dot {
  width: 6px;
  height: 6px;
  flex-shrink: 0;
  border-radius: 50%;
  background: var(--muted-foreground);
}
.dot.ok {
  background: #2e9e5b;
}
.dot.warn {
  background: var(--signal);
}

.card {
  display: flex;
  flex-direction: column;
  gap: 12px;
  padding: 12px;
  border: 1px solid var(--hairline);
  border-radius: var(--radius-surface);
  background: var(--surface);
}

.row {
  display: flex;
  min-width: 0;
  align-items: flex-start;
  gap: 12px;
}
.row-text {
  display: flex;
  min-width: 0;
  flex: 1;
  flex-direction: column;
  gap: 2px;
}
.row-title {
  display: -webkit-box;
  overflow: hidden;
  -webkit-box-orient: vertical;
  -webkit-line-clamp: 2;
  font-size: 15px;
  font-weight: 600;
  line-height: 20px;
  overflow-wrap: anywhere;
}
.row-title.one-line {
  display: block;
  font-size: 14px;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.meta {
  display: flex;
  min-width: 0;
  margin: 0;
  color: var(--muted-foreground);
  font-size: 13px;
  line-height: 20px;
}
.meta > .host {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.meta > * + *::before {
  margin-inline: 6px;
  content: "·";
}

.thumb {
  position: relative;
  display: flex;
  width: 80px;
  height: 60px;
  flex-shrink: 0;
  align-items: center;
  justify-content: center;
  overflow: hidden;
  border-radius: 12px;
  background: var(--sunken);
  color: var(--muted-foreground);
  font-size: 15px;
  font-weight: 600;
  text-transform: uppercase;
}
.thumb::after {
  position: absolute;
  inset: 0;
  border: 0.5px solid color-mix(in srgb, var(--foreground) 10%, transparent);
  border-radius: inherit;
  content: "";
}
.thumb.small {
  width: 44px;
  height: 44px;
  border-radius: 22%;
  font-size: 13px;
}
.thumb-image {
  width: 100%;
  height: 100%;
  object-fit: cover;
}
.thumb-icon {
  width: 20px;
  height: 20px;
}

.play {
  position: absolute;
  width: 18px;
  height: 18px;
  border-radius: 50%;
  background: rgb(0 0 0 / 55%);
}
.play::before {
  position: absolute;
  top: 5px;
  left: 7px;
  border-block: 4px solid transparent;
  border-left: 6px solid #fff;
  content: "";
}

.link.post {
  align-items: flex-start;
}
.byline > .author {
  display: flex;
  min-width: 0;
  align-items: center;
  gap: 4px;
  overflow: hidden;
  white-space: nowrap;
}
.avatar {
  width: 16px;
  height: 16px;
  flex-shrink: 0;
  border-radius: 50%;
  object-fit: cover;
}
.name {
  flex-shrink: 0;
  max-width: 180px;
  overflow: hidden;
  color: var(--foreground);
  font-weight: 600;
  text-overflow: ellipsis;
}
.verified {
  flex-shrink: 0;
  color: var(--foreground);
}
.handle {
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
}
.post-text {
  display: -webkit-box;
  overflow: hidden;
  -webkit-box-orient: vertical;
  -webkit-line-clamp: 2;
  font-size: 14px;
  line-height: 20px;
  overflow-wrap: anywhere;
}
.meta > .unavailable {
  flex-shrink: 0;
  white-space: nowrap;
}

.tags {
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
  margin: 0;
  padding: 0;
  list-style: none;
}
.tag {
  display: inline-flex;
  height: 24px;
  align-items: center;
  padding-inline: 8px;
  border-radius: var(--radius-control);
  background: var(--pressed);
  color: var(--muted-foreground);
  font-size: 13px;
  white-space: nowrap;
}

.button {
  display: inline-flex;
  height: var(--control-md);
  flex-shrink: 0;
  align-items: center;
  justify-content: center;
  padding-inline: 14px;
  border-radius: var(--radius-control);
  font: inherit;
  font-weight: 500;
  white-space: nowrap;
  cursor: pointer;
}
.button:disabled {
  cursor: default;
  opacity: 0.5;
}
.button.wide {
  width: 100%;
}

.all {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  padding-inline: 4px;
}
.undo-all {
  position: relative;
  overflow: hidden;
}
.countdown {
  position: absolute;
  inset: auto 0 0 0;
  height: 2px;
  transform-origin: left;
  background: var(--signal);
  animation: drain 8s linear forwards;
}
@keyframes drain {
  to {
    transform: scaleX(0);
  }
}
@media (prefers-reduced-motion: reduce) {
  .countdown {
    animation: none;
  }
}
.today {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 8px 12px;
  border: 1px solid var(--hairline);
  border-radius: var(--radius-control);
  background: transparent;
  color: var(--foreground);
  font: inherit;
  cursor: pointer;
}
.today:hover {
  background: var(--surface);
}
.today span:last-child {
  color: var(--signal);
}
.save-row {
  display: flex;
  gap: 8px;
}
.grow {
  flex: 1;
}
.space {
  display: flex;
  max-width: 45%;
}
.space .field {
  width: 100%;
  cursor: pointer;
  text-overflow: ellipsis;
}
.visually-hidden {
  position: absolute;
  width: 1px;
  height: 1px;
  overflow: hidden;
  clip-path: inset(50%);
}
.tick {
  color: var(--muted-foreground);
}
.tick.done {
  color: var(--signal);
}
.meta-inline {
  color: var(--muted-foreground);
  font-weight: 400;
}
.saved-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
}
.saved {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  font-weight: 500;
}
.choices {
  display: flex;
  gap: 8px;
}
.button.danger {
  color: var(--destructive);
}
.error {
  margin: 0;
  color: var(--destructive);
  font-size: 13px;
}

.tools {
  display: flex;
  gap: 8px;
}
.field {
  min-width: 0;
  height: var(--control-md);
  flex: 1;
  padding-inline: 12px;
  border-radius: var(--radius-control);
  color: var(--foreground);
  font: inherit;
}
.field::placeholder {
  color: var(--muted-foreground);
  opacity: 1;
}

.group-header {
  display: flex;
  align-items: center;
  gap: 12px;
  padding-inline: 4px;
}
.group-header h2 {
  margin: 0;
  font-size: 13px;
  font-weight: 600;
  letter-spacing: 0.06em;
  line-height: 20px;
  text-transform: uppercase;
}
.rule {
  height: 1px;
  flex: 1;
  background: var(--hairline);
}
.claude {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  padding: 10px 12px;
  border: 1px solid var(--hairline);
  border-radius: var(--radius-control);
}
.claude .row-text {
  min-width: 0;
  flex: 1;
}
.switch {
  flex-shrink: 0;
  padding: 0;
  border: 0;
  background: none;
  color: var(--signal);
  font: inherit;
  font-size: 13px;
  cursor: pointer;
}
.button.small {
  height: var(--control-sm);
  padding-inline: 10px;
  font-size: 13px;
}
.stack {
  display: flex;
  width: 64px;
  flex-shrink: 0;
  align-items: center;
  padding-left: 6px;
}
.stack-icon {
  display: flex;
  width: 24px;
  height: 24px;
  align-items: center;
  justify-content: center;
  margin-left: -6px;
  border: 1px solid var(--hairline);
  border-radius: 50%;
  background: var(--surface);
}
.stack-icon img {
  width: 14px;
  height: 14px;
}
.group {
  align-items: center;
  padding: 6px 4px;
}
.recent-section {
  display: flex;
  min-height: 0;
  flex-direction: column;
}
.recent {
  display: flex;
  min-height: 0;
  flex-direction: column;
  margin: 4px 0 0;
  padding: 0;
  overflow-x: hidden;
  overflow-y: auto;
  list-style: none;
}
.link {
  align-items: center;
  padding: 6px 4px;
  border-radius: var(--radius-control);
  color: inherit;
  text-decoration: none;
}
.link:hover {
  background: var(--surface);
}
.empty {
  padding-inline: 4px;
}
</style>

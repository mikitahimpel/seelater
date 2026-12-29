<script setup lang="ts">
import { Languages, Monitor, Moon, Settings, Sun } from "@lucide/vue";
import AccountMenu from "@seelater/web-auth/account-menu";
import * as Catalogs from "@seelater/web-i18n/catalogs";
import { useI18n } from "@seelater/web-i18n/i18n";
import * as Theme from "@seelater/web-platform/theme";
import { useSaveTypedLink } from "@seelater/web-links/save-typed-link";
import SearchBox from "@seelater/web-search/search-box";
import AppBar from "@seelater/web-ui/app-bar";
import AppBarSearch from "@seelater/web-ui/app-bar-search";
import DropdownMenuItem from "@seelater/web-ui/dropdown-menu-item";
import DropdownMenuLabel from "@seelater/web-ui/dropdown-menu-label";
import DropdownMenuRadioGroup from "@seelater/web-ui/dropdown-menu-radio-group";
import DropdownMenuRadioItem from "@seelater/web-ui/dropdown-menu-radio-item";
import DropdownMenuSeparator from "@seelater/web-ui/dropdown-menu-separator";
import LogoMark from "@seelater/web-ui/logo-mark";
import NavBar from "@seelater/web-ui/nav-bar";
import NavTab from "@seelater/web-ui/nav-tab";
import StatusDot from "@seelater/web-ui/status-dot";
import Wordmark from "@seelater/web-ui/wordmark";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import { injectRegistry, useAtomSet, useAtomValue } from "@effect/atom-vue";
import { computed, onBeforeUnmount, onMounted, ref } from "vue";
import { RouterLink, useRoute, useRouter } from "vue-router";
import * as AppNetwork from "./app-network.ts";
import * as AppPrefetch from "./app-prefetch.ts";
import * as AppShortcuts from "./app-shortcuts.ts";
import CommandBar from "./command-bar.vue";
import * as MembersAtoms from "@seelater/web-settings/members-atoms";
import * as ThemeAtoms from "@seelater/web-settings/theme-atoms";

const route = useRoute();
const router = useRouter();
const saveTypedLink = useSaveTypedLink();
const i18n = useI18n();

const nav = [
  { name: "today", label: "shell.nav.today" },
  { name: "links", label: "shell.nav.inbox" },
  { name: "open-tabs", label: "shell.nav.openNow" },
] as const;

const heading = ref<string>();
const stopBefore = router.beforeEach((to) => {
  heading.value = to.path;
});
const stopAfter = router.afterEach(() => {
  heading.value = undefined;
});
const stopError = router.onError(() => {
  heading.value = undefined;
});
onBeforeUnmount(() => {
  stopBefore();
  stopAfter();
  stopError();
});

const current = computed(() => {
  const here = heading.value ?? route.path;
  return nav.find((item) => {
    const path = router.resolve({ name: item.name }).path;
    return here === path || here.startsWith(`${path}/`);
  });
});

const registry = injectRegistry();
const prefetch = (name: string) => {
  if (route.name !== name) AppPrefetch.prefetch(name, registry);
};

const listen = useAtomSet(() => AppShortcuts.listen);
const listenGo = useAtomSet(() => AppShortcuts.listenGo);
onMounted(() => {
  listen();
  listenGo({ go: (destination) => void router.push({ name: destination }) });
});

const online = useAtomValue(() => AppNetwork.online);
const offline = computed(() => AsyncResult.isSuccess(online.value) && !online.value.value);
const status = computed(() =>
  AsyncResult.isSuccess(online.value)
    ? i18n.t(offline.value ? "shell.sync.offline" : "shell.sync.online")
    : "",
);
const statusHint = computed(() =>
  i18n.t(offline.value ? "shell.sync.offlineHint" : "shell.sync.onlineHint"),
);

const account = useAtomValue(() => MembersAtoms.profile);
const accountName = computed(() =>
  AsyncResult.isSuccess(account.value) ? account.value.value.displayName : undefined,
);
const openSettings = () => router.push({ name: "settings" });

const theme = useAtomValue(() => ThemeAtoms.state);
const setPreference = useAtomSet(() => ThemeAtoms.setPreference);
const preference = computed(() =>
  AsyncResult.isSuccess(theme.value) ? theme.value.value.preference : Theme.defaultPreference,
);
const themes = [
  { value: "system", label: "shell.theme.system", icon: Monitor },
  { value: "light", label: "shell.theme.light", icon: Sun },
  { value: "dark", label: "shell.theme.dark", icon: Moon },
] as const;
const pickTheme = (value: unknown) => {
  const option = themes.find((candidate) => candidate.value === value);
  if (option !== undefined) setPreference(option.value);
};

const languages = i18n.languages.map((value) => ({ value, label: Catalogs.nameOf(value) }));
const pickLanguage = (value: unknown) => {
  const option = languages.find((candidate) => candidate.value === value);
  if (option !== undefined) void i18n.setLanguage(option.value);
};
</script>

<template>
  <AppBar>
    <Wordmark as-child>
      <RouterLink :to="{ name: 'links' }"><LogoMark /><span>SeeLater</span></RouterLink>
    </Wordmark>

    <NavBar :label="i18n.t('shell.nav.label')">
      <RouterLink
        v-for="item in nav"
        :key="item.name"
        v-slot="{ href, navigate }"
        :to="{ name: item.name }"
        custom
      >
        <NavTab as-child :active="item === current">
          <a
            :href="href"
            :aria-current="item === current ? 'page' : undefined"
            @click="navigate"
            @pointerenter="prefetch(item.name)"
            @touchstart.passive="prefetch(item.name)"
            @focus="prefetch(item.name)"
          >
            {{ i18n.t(item.label) }}
          </a>
        </NavTab>
      </RouterLink>
    </NavBar>

    <AppBarSearch><SearchBox :save="saveTypedLink" /></AppBarSearch>
    <CommandBar />

    <div class="flex shrink-0 items-center">
      <AccountMenu
        :alert="offline ? i18n.t('shell.sync.offlineAlert') : undefined"
        :heading="accountName"
      >
        <DropdownMenuItem
          v-bind="{
            'data-test': 'open-settings',
            onPointerenter: () => prefetch('settings'),
            onFocus: () => prefetch('settings'),
          }"
          @select="openSettings"
        >
          <Settings aria-hidden="true" />
          {{ i18n.t("shell.menu.settings") }}
        </DropdownMenuItem>
        <DropdownMenuSeparator />
        <DropdownMenuLabel>{{ i18n.t("shell.menu.theme") }}</DropdownMenuLabel>
        <DropdownMenuRadioGroup
          :model-value="preference"
          data-test="theme"
          @update:model-value="pickTheme"
        >
          <DropdownMenuRadioItem v-for="option in themes" :key="option.value" :value="option.value">
            <component :is="option.icon" aria-hidden="true" />
            {{ i18n.t(option.label) }}
          </DropdownMenuRadioItem>
        </DropdownMenuRadioGroup>
        <DropdownMenuSeparator />
        <DropdownMenuLabel>{{ i18n.t("shell.menu.language") }}</DropdownMenuLabel>
        <DropdownMenuRadioGroup
          :model-value="i18n.language"
          data-test="language"
          @update:model-value="pickLanguage"
        >
          <DropdownMenuRadioItem
            v-for="option in languages"
            :key="option.value"
            :value="option.value"
            v-bind="{ lang: option.value }"
          >
            <Languages aria-hidden="true" />
            {{ option.label }}
          </DropdownMenuRadioItem>
        </DropdownMenuRadioGroup>
        <DropdownMenuSeparator />
        <DropdownMenuLabel
          class="flex items-center gap-2"
          v-bind="{ title: statusHint, 'data-testid': 'sync-status' }"
        >
          <StatusDot :tone="offline ? 'signal' : 'muted'" />
          <span aria-live="polite">{{ status }}</span>
        </DropdownMenuLabel>
      </AccountMenu>
    </div>
  </AppBar>
</template>

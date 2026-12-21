<script setup lang="ts">
import { Monitor, Moon, Settings, Sun } from "@lucide/vue";
import AccountMenu from "@seelater/web-auth/account-menu";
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

const nav = [
  { name: "today", label: "Today" },
  { name: "links", label: "Inbox" },
  { name: "open-tabs", label: "Open now" },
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
const status = computed(() =>
  AsyncResult.isSuccess(online.value) ? (online.value.value ? "Online" : "Offline") : "",
);
const statusHint = computed(() =>
  status.value === "Offline"
    ? "Offline: showing what was loaded last"
    : "Online: changes sync as they happen",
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
  { value: "system", label: "System", icon: Monitor },
  { value: "light", label: "Light", icon: Sun },
  { value: "dark", label: "Dark", icon: Moon },
] as const;
const pickTheme = (value: unknown) => {
  const option = themes.find((candidate) => candidate.value === value);
  if (option !== undefined) setPreference(option.value);
};
</script>

<template>
  <AppBar>
    <Wordmark as-child>
      <RouterLink :to="{ name: 'links' }"><LogoMark /><span>SeeLater</span></RouterLink>
    </Wordmark>

    <NavBar label="Main">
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
            {{ item.label }}
          </a>
        </NavTab>
      </RouterLink>
    </NavBar>

    <AppBarSearch><SearchBox :save="saveTypedLink" /></AppBarSearch>
    <CommandBar />

    <div class="flex shrink-0 items-center">
      <AccountMenu :alert="status === 'Offline' ? 'offline' : undefined" :heading="accountName">
        <DropdownMenuItem
          v-bind="{
            'data-test': 'open-settings',
            onPointerenter: () => prefetch('settings'),
            onFocus: () => prefetch('settings'),
          }"
          @select="openSettings"
        >
          <Settings aria-hidden="true" />
          Settings
        </DropdownMenuItem>
        <DropdownMenuSeparator />
        <DropdownMenuLabel>Theme</DropdownMenuLabel>
        <DropdownMenuRadioGroup :model-value="preference" @update:model-value="pickTheme">
          <DropdownMenuRadioItem v-for="option in themes" :key="option.value" :value="option.value">
            <component :is="option.icon" aria-hidden="true" />
            {{ option.label }}
          </DropdownMenuRadioItem>
        </DropdownMenuRadioGroup>
        <DropdownMenuSeparator />
        <DropdownMenuLabel
          class="flex items-center gap-2"
          v-bind="{ title: statusHint, 'data-testid': 'sync-status' }"
        >
          <StatusDot :tone="status === 'Offline' ? 'signal' : 'muted'" />
          <span aria-live="polite">{{ status }}</span>
        </DropdownMenuLabel>
      </AccountMenu>
    </div>
  </AppBar>
</template>

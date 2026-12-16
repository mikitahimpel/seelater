import * as AtomVue from "@effect/atom-vue";
import * as LiveLinks from "@stash/web-api-client/live-links";
import * as Auth from "@stash/web-auth/routes";
import { createApp } from "vue";
import { createWebHistory } from "vue-router";
import AppLayout from "@stash/web-shell/app-layout";
import * as AppPrefetch from "@stash/web-shell/app-prefetch";
import * as AppRegistry from "@stash/web-shell/app-registry";
import * as AppRouter from "@stash/web-shell/app-router";
import * as ThemeAtoms from "@stash/web-settings/theme-atoms";
import "./styles.css";

const registry = AppRegistry.make();
registry.mount(ThemeAtoms.state);

const router = AppRouter.make(createWebHistory(import.meta.env.BASE_URL), registry);
let leaveLive: (() => void) | undefined;
router.afterEach((to) => {
  if (Auth.isPublic(to)) {
    leaveLive?.();
    leaveLive = undefined;
  } else leaveLive ??= registry.mount(LiveLinks.connection);
});

const app = createApp(AppLayout).provide(AtomVue.registryKey, registry).use(router);
void router.isReady().then(() => {
  app.mount("#app");
  AppPrefetch.preloadWhenIdle(Auth.isPublic(router.currentRoute.value) ? undefined : registry);
});

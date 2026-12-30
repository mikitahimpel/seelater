import * as AtomVue from "@effect/atom-vue";
import * as LiveLinks from "@seelater/web-api-client/live-links";
import * as Auth from "@seelater/web-auth/routes";
import { createApp } from "vue";
import { createWebHistory } from "vue-router";
import AppLayout from "@seelater/web-shell/app-layout";
import * as AppI18n from "@seelater/web-shell/app-i18n";
import * as AppPrefetch from "@seelater/web-shell/app-prefetch";
import * as AppRegistry from "@seelater/web-shell/app-registry";
import * as AppRouter from "@seelater/web-shell/app-router";
import * as ThemeAtoms from "@seelater/web-settings/theme-atoms";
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
const route = () => router.currentRoute.value.name;
void Promise.all([AppI18n.start(registry, route), router.isReady()]).then(([i18n]) => {
  app.use(i18n).mount("#app");
  AppPrefetch.preloadWhenIdle(Auth.isPublic(router.currentRoute.value) ? undefined : registry);
});

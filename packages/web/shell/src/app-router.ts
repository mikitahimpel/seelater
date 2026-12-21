import * as Connect from "@seelater/web-connect/routes";
import * as AuthGuard from "@seelater/web-auth/auth-guard";
import * as Auth from "@seelater/web-auth/routes";
import type * as AtomRegistry from "effect/reactivity/AtomRegistry";
import * as Links from "@seelater/web-links/routes";
import * as Today from "@seelater/web-links/today-routes";
import * as OpenTabs from "@seelater/web-open-tabs/routes";
import { nextTick } from "vue";
import { createRouter, type Router, type RouterHistory, type RouteRecordRaw } from "vue-router";
import * as Search from "@seelater/web-search/routes";
import * as Settings from "@seelater/web-settings/routes";
import * as PageScroll from "@seelater/web-platform/page-scroll";
import * as ViewTransition from "@seelater/web-platform/view-transition";
import * as AppPrefetch from "./app-prefetch.ts";

export const featureRoutes: ReadonlyArray<RouteRecordRaw> = [
  ...Today.routes,
  ...Links.routes,
  ...Search.routes,
  ...OpenTabs.routes,
  ...Connect.routes,
  ...Settings.routes,
];

export const devRoutes: ReadonlyArray<RouteRecordRaw> = import.meta.env.DEV
  ? [
      {
        path: "/_ui",
        name: "ui-gallery",
        component: () => import("./ui-gallery-route.vue"),
        meta: { public: true },
      },
    ]
  : [];

export const routes: ReadonlyArray<RouteRecordRaw> = [
  { path: "/", redirect: { name: "links" } },
  ...Auth.routes,
  ...featureRoutes,
  ...devRoutes,
  { path: "/:pathMatch(.*)*", redirect: "/links" },
];

const headerClearance = 120;

export const make = (history: RouterHistory, registry: AtomRegistry.AtomRegistry): Router => {
  const left = new Map<unknown, { readonly fullPath: string; readonly top: number }>();
  const router = createRouter({
    history,
    routes: [...routes],
    scrollBehavior: (to, from, saved) => {
      if (saved) return saved;
      if (to.hash !== "") return { el: to.hash, top: headerClearance };
      if (to.path === from.path) return false;
      const place = left.get(to.name);
      return { top: place?.fullPath === to.fullPath ? place.top : 0 };
    },
  });
  router.beforeEach((_to, from) => {
    if (typeof from.name === "string" && AppPrefetch.tabNames.includes(from.name)) {
      left.set(from.name, { fullPath: from.fullPath, top: PageScroll.pageScrollTop() });
    }
  });
  let transition: ViewTransition.Transition | undefined;
  const settle = () => {
    const current = transition;
    transition = undefined;
    if (current !== undefined) void nextTick(current.finish);
  };
  router.beforeResolve((to, from) => {
    settle();
    if (to.name === "link-details" || from.name === "link-details") {
      transition = ViewTransition.begin();
    }
  });
  router.afterEach(settle);
  router.onError(settle);
  AuthGuard.install(router, registry);
  Settings.installRedirects(router);
  return router;
};

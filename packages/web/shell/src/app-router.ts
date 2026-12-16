import * as Connect from "@stash/web-connect/routes";
import * as AuthGuard from "@stash/web-auth/auth-guard";
import * as Auth from "@stash/web-auth/routes";
import type * as AtomRegistry from "effect/reactivity/AtomRegistry";
import * as Links from "@stash/web-links/routes";
import * as OpenTabs from "@stash/web-open-tabs/routes";
import { createRouter, type Router, type RouterHistory, type RouteRecordRaw } from "vue-router";
import * as Search from "@stash/web-search/routes";
import * as Settings from "@stash/web-settings/routes";
import * as PageScroll from "@stash/web-platform/page-scroll";
import * as AppPrefetch from "./app-prefetch.ts";

export const featureRoutes: ReadonlyArray<RouteRecordRaw> = [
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
  AuthGuard.install(router, registry);
  Settings.installRedirects(router);
  return router;
};

import * as ConnectStatus from "@seelater/web-connect/connect-status";
import * as ConnectRoutes from "@seelater/web-connect/routes";
import type * as AtomRegistry from "effect/reactivity/AtomRegistry";
import type { RouteLocationNormalized, RouteLocationRaw, RouteRecordRaw, Router } from "vue-router";
import * as SettingsSections from "./settings-sections.ts";

const layout = () => import("./settings-layout.vue");
const accountPage = () => import("./account/account-section.vue");
const devicesPage = () => import("./devices/devices-section.vue");
const membersPage = () => import("./members/members-section.vue");
const developerPage = () => import("./developer/developer-section.vue");

const isSource = (value: unknown): value is ConnectStatus.Source =>
  typeof value === "string" && (ConnectStatus.sources as ReadonlyArray<string>).includes(value);

export const legacyTarget = (
  to: Pick<RouteLocationNormalized, "query" | "hash">,
): RouteLocationRaw | undefined => {
  if (isSource(to.query.guide) || to.hash === ConnectRoutes.connectionsHash) {
    const query = isSource(to.query.guide) ? { guide: to.query.guide } : {};
    return { name: SettingsSections.devices.name, query };
  }
  if (to.hash === "#security" || to.query.signin !== undefined) {
    return { name: SettingsSections.account.name, query: to.query };
  }
  return undefined;
};

export const routes: ReadonlyArray<RouteRecordRaw> = [
  {
    path: "/settings",
    component: layout,
    children: [
      {
        path: "",
        name: "settings",
        component: accountPage,
      },
      {
        path: SettingsSections.account.path,
        name: SettingsSections.account.name,
        component: accountPage,
      },
      {
        path: SettingsSections.devices.path,
        name: SettingsSections.devices.name,
        component: devicesPage,
        props: (route) => (isSource(route.query.guide) ? { guide: route.query.guide } : {}),
      },
      {
        path: SettingsSections.members.path,
        name: SettingsSections.members.name,
        component: membersPage,
      },
      {
        path: SettingsSections.developer.path,
        name: SettingsSections.developer.name,
        component: developerPage,
      },
    ],
  },
];

export const installRedirects = (router: Router): void => {
  router.beforeEach((to) => (to.name === "settings" ? (legacyTarget(to) ?? true) : true));
};

export const preload = (): void => {
  void layout();
  void accountPage();
  void devicesPage();
  void membersPage();
  void developerPage();
};

export const prefetch = (registry: AtomRegistry.AtomRegistry): void => {
  preload();
  void import("./settings-prefetch.ts").then((module) => module.run(registry));
};

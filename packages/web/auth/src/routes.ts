import * as Invite from "@seelater/contracts-domain/invite";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";
import type {
  LocationQuery,
  RouteLocationNormalized,
  RouteLocationRaw,
  RouteRecordRaw,
} from "vue-router";

export const login = "login";

export const returnParam = "redirect";

export const loginFor = (path: string): RouteLocationRaw => ({
  name: login,
  query: path === "/" ? {} : { [returnParam]: path },
});

export const returnTo = (query: LocationQuery): string => {
  const value = query[returnParam];
  const path = typeof value === "string" ? value : undefined;
  return path !== undefined && path.startsWith("/") && !path.startsWith("//") ? path : "/";
};

export const isServerPath = (path: string): boolean => /^\/(authorize|api)(\/|\?|$)/.test(path);

export const isPublic = (route: Pick<RouteLocationNormalized, "meta">): boolean =>
  route.meta["public"] === true;

export const invite = "invite";

const decodeInvite = Schema.decodeUnknownOption(Invite.InviteToken);

export const inviteOf = (
  params: RouteLocationNormalized["params"],
): Invite.InviteToken | undefined => Option.getOrUndefined(decodeInvite(params["token"]));

const page = () => import("./login-page.vue");

export const routes: ReadonlyArray<RouteRecordRaw> = [
  { path: "/login", name: login, component: page, meta: { public: true } },
  {
    path: `${Invite.invitePath}:token`,
    name: invite,
    component: page,
    props: (route) => ({ invite: inviteOf(route.params) ?? null }),
    meta: { public: true },
  },
];

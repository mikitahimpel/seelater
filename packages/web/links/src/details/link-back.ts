import type * as Catalogs from "@seelater/web-i18n/catalogs";
import type { Router } from "vue-router";

export interface Back {
  readonly label: Catalogs.MessageKey;
  readonly history: boolean;
}

export const from = (router: Pick<Router, "options" | "resolve">): Back => {
  const previous = router.options.history.state["back"];
  const route = typeof previous === "string" ? router.resolve(previous) : undefined;
  return route?.name !== "links"
    ? { label: "links.back.inbox", history: false }
    : { label: route.query["q"] ? "links.back.results" : "links.back.inbox", history: true };
};

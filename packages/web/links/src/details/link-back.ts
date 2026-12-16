import type { Router } from "vue-router";

export interface Back {
  readonly label: string;
  readonly history: boolean;
}

export const from = (router: Pick<Router, "options" | "resolve">): Back => {
  const previous = router.options.history.state["back"];
  const route = typeof previous === "string" ? router.resolve(previous) : undefined;
  return route?.name !== "links"
    ? { label: "Inbox", history: false }
    : { label: route.query["q"] ? "Results" : "Inbox", history: true };
};

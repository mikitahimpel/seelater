import * as Links from "@seelater/web-links/routes";
import * as Today from "@seelater/web-links/today-routes";
import * as OpenTabs from "@seelater/web-open-tabs/routes";
import * as Idle from "@seelater/web-platform/idle";
import * as Settings from "@seelater/web-settings/routes";
import type * as AtomRegistry from "effect/reactivity/AtomRegistry";

const tabs: Readonly<
  Record<
    string,
    {
      readonly preload: () => void;
      readonly prefetch: (registry: AtomRegistry.AtomRegistry) => void;
    }
  >
> = {
  today: Today,
  links: Links,
  "open-tabs": OpenTabs,
  settings: Settings,
};

export const tabNames: ReadonlyArray<string> = Object.keys(tabs);

export const preloadWhenIdle = (registry?: AtomRegistry.AtomRegistry): (() => void) =>
  Idle.whenIdle(() => {
    for (const tab of Object.values(tabs)) {
      if (registry === undefined) tab.preload();
      else tab.prefetch(registry);
    }
  });

export const prefetch = (name: string, registry: AtomRegistry.AtomRegistry): void =>
  tabs[name]?.prefetch(registry);

import * as AtomVue from "@effect/atom-vue";
import * as ApiTesting from "@seelater/web-api-client/testing";
import * as PlatformTesting from "@seelater/web-platform/testing";
import * as SearchAtoms from "@seelater/web-search/search-atoms";
import SearchBox from "@seelater/web-search/search-box";
import { flushPromises, mount } from "@vue/test-utils";
import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import { defineComponent, h } from "vue";
import { createMemoryHistory, createRouter, RouterView } from "vue-router";
import * as ConnectAtoms from "@seelater/web-connect/connect-atoms";
import * as LinksAtoms from "../src/links-atoms.ts";
import * as InboxShortcuts from "../src/list/inbox-shortcuts.ts";
import { useSaveTypedLink } from "../src/list/save-typed-link.ts";
import { routes } from "../src/routes.ts";
import * as TodayRoutes from "../src/today/today-routes.ts";

const withField = defineComponent({
  setup: () => {
    const save = useSaveTypedLink();
    return () => h("div", [h(SearchBox, { save }), h(RouterView)]);
  },
});

export const mountAt = async (
  path: string,
  api: ApiTesting.Routes,
  options: { readonly field?: boolean } = {},
) => {
  const settings = {
    path: "/settings/devices",
    name: "settings-devices",
    component: { render: () => null },
  };
  const router = createRouter({
    history: createMemoryHistory(),
    routes: [...routes, ...TodayRoutes.routes, settings],
  });
  await router.push(path);
  const keyboard = Layer.build(PlatformTesting.layerKeyboard).pipe(Effect.scoped, Effect.runSync);
  const registry = ApiTesting.makeRegistry(api, {
    initialValues: [
      [InboxShortcuts.keyboard, Layer.succeedContext(keyboard)],
      [SearchAtoms.recentLayer, PlatformTesting.layerRecentSearches],
      [LinksAtoms.clipboard, PlatformTesting.layerClipboard],
      [ConnectAtoms.dismissalsLayer, PlatformTesting.layerDismissals],
    ],
  });
  const root =
    options.field === true ? withField : defineComponent({ render: () => h(RouterView) });
  const wrapper = mount(root, {
    attachTo: "body",
    global: { plugins: [router], provide: { [AtomVue.registryKey]: registry } },
  });
  await settle();
  const press = async (key: string) => {
    const taken = Effect.runSync(
      Context.get(keyboard, PlatformTesting.TestKeyboard).press({ key }),
    );
    await settle();
    return taken;
  };
  return { wrapper, router, registry, press };
};

export const settle = async () => {
  for (let i = 0; i < 5; i++) {
    await flushPromises();
    await new Promise((resolve) => setTimeout(resolve, 0));
  }
};

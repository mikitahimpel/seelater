import type * as OptionsActions from "@seelater/ext-options/options-actions";
import type * as OptionsView from "@seelater/ext-options/options-view";

const webOrigin = "https://seelater.example.com";
const minute = 60_000;

const notPaired: OptionsView.View = { _tag: "NotPaired", webOrigin };

const views = {
  unpaired: notPaired,
  pairing: notPaired,
  paired: {
    _tag: "Paired",
    webOrigin,
    deviceName: "Zen on the desk",
    mode: "view",
    lastSave: {
      title: "Small tools that earn their place on a crowded toolbar",
      at: Date.now() - 12 * minute,
    },
    tabSync: { at: Date.now() - 3 * minute, tabs: 14 },
  },
  loading: notPaired,
  error: { _tag: "Unreachable", webOrigin },
} satisfies Record<string, OptionsView.View>;

export type State = keyof typeof views;

export const states = Object.keys(views) as ReadonlyArray<State>;

export const actions = (state: State): OptionsActions.Actions => ({
  load: () => (state === "loading" ? new Promise(() => {}) : Promise.resolve(views[state])),
  connect: (_webOrigin, onCheck, signal) => {
    onCheck("k3Xf");
    return new Promise((_resolve, reject) => {
      signal.addEventListener("abort", () => reject(new Error("cancelled")));
    });
  },
  saveToken: async () => ({ _tag: "Failed", message: "The preview saves nothing." }),
  openSeeLater: async () => {},
  setMode: async () => ({ _tag: "Failed", message: "The preview changes nothing." }),
  syncTabs: async () => ({ _tag: "Synced" }),
  disconnect: async () => {},
  takeConnectRequest: async () => false,
});

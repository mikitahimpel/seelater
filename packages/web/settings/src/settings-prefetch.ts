import * as ApiAtoms from "@stash/web-api-client/api-atoms";
import * as ConnectAtoms from "@stash/web-connect/connect-atoms";
import type * as AtomRegistry from "effect/reactivity/AtomRegistry";
import * as MembersAtoms from "./members/members-atoms.ts";
import * as SettingsAtoms from "./settings-atoms.ts";

export const run = (registry: AtomRegistry.AtomRegistry): (() => void) =>
  ApiAtoms.prefetch(registry, [
    SettingsAtoms.devices,
    SettingsAtoms.tokens,
    SettingsAtoms.reports,
    ConnectAtoms.devices,
    ConnectAtoms.activity,
    ConnectAtoms.tokens,
    MembersAtoms.account,
    MembersAtoms.profile,
  ]);

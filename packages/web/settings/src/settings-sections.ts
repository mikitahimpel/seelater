import type * as Catalogs from "@seelater/web-i18n/catalogs";

export interface Section {
  readonly name: string;
  readonly path: string;
  readonly title: Catalogs.MessageKey;
  readonly ownerOnly: boolean;
}

export const account: Section = {
  name: "settings-account",
  path: "account",
  title: "settings.section.account",
  ownerOnly: false,
};
export const devices: Section = {
  name: "settings-devices",
  path: "devices",
  title: "settings.section.devices",
  ownerOnly: false,
};
export const members: Section = {
  name: "settings-members",
  path: "members",
  title: "settings.section.members",
  ownerOnly: true,
};
export const developer: Section = {
  name: "settings-developer",
  path: "developer",
  title: "settings.section.developer",
  ownerOnly: false,
};

export const all: ReadonlyArray<Section> = [account, devices, members, developer];

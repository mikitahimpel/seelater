export interface Section {
  readonly name: string;
  readonly path: string;
  readonly title: string;
  readonly ownerOnly: boolean;
}

export const account: Section = {
  name: "settings-account",
  path: "account",
  title: "Account",
  ownerOnly: false,
};
export const devices: Section = {
  name: "settings-devices",
  path: "devices",
  title: "Devices & connections",
  ownerOnly: false,
};
export const members: Section = {
  name: "settings-members",
  path: "members",
  title: "Members",
  ownerOnly: true,
};
export const developer: Section = {
  name: "settings-developer",
  path: "developer",
  title: "Developer",
  ownerOnly: false,
};

export const all: ReadonlyArray<Section> = [account, devices, members, developer];

import * as Clipboard from "@effect/platform-browser/Clipboard";
import * as Invite from "@seelater/contracts-domain/invite";
import type * as User from "@seelater/contracts-domain/user";
import * as ApiAtoms from "@seelater/web-api-client/api-atoms";
import type * as Translator from "@seelater/web-i18n/translator";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as Atom from "effect/reactivity/Atom";
import * as SettingsAtoms from "../settings-atoms.ts";

export const account = ApiAtoms.query(["account", "links"], (client) => client.members.me());

export const profile = ApiAtoms.query(["profile"], (client) => client.members.me());

export const members = ApiAtoms.query(["members"], (client) => client.members.list());

export const invites = ApiAtoms.query(["invites"], (client) => client.invites.list());

export const createInvite = ApiAtoms.mutation(["invites"], (client) => client.invites.create());

export const revokeInvite = ApiAtoms.mutation(["invites"], (client, id: Invite.InviteId) =>
  client.invites.revoke({ params: { id } }),
);

export const removeMember = ApiAtoms.mutation(["members", "invites"], (client, id: User.UserId) =>
  client.members.remove({ params: { id } }),
);

export const inviteLink = (origin: string, token: Invite.InviteToken): string =>
  `${origin}${Invite.invitePath}${token}`;

export const openInvites = (
  all: ReadonlyArray<Invite.Invite>,
  now: DateTime.Utc,
): ReadonlyArray<Invite.Invite> =>
  all
    .filter(
      (invite) =>
        invite.acceptedAt === null &&
        invite.revokedAt === null &&
        DateTime.isGreaterThan(invite.expiresAt, now),
    )
    .sort((a, b) => DateTime.toEpochMillis(a.expiresAt) - DateTime.toEpochMillis(b.expiresAt));

export const formatExpiry = (
  expiresAt: DateTime.Utc,
  now: DateTime.Utc,
  translator: Translator.Translator,
): string => {
  const hours = (DateTime.toEpochMillis(expiresAt) - DateTime.toEpochMillis(now)) / 3_600_000;
  if (hours < 1) return translator.t("settings.expiry.underHour");
  if (hours < 24) return translator.t("settings.expiry.hours", { count: Math.floor(hours) });
  return translator.t("settings.expiry.days", { count: Math.floor(hours / 24) });
};

export const quotaNotice = (
  ai: User.AiUsage,
  translator: Translator.Translator,
): string | undefined => {
  if (ai.dailyQuota === null) return undefined;
  const used = translator.t("settings.quota.used", {
    used: Math.min(ai.usedToday, ai.dailyQuota),
    quota: ai.dailyQuota,
  });
  if (ai.usedToday < ai.dailyQuota) return used;
  const later =
    ai.waiting > 0
      ? translator.t("settings.quota.waiting", { count: ai.waiting })
      : translator.t("settings.quota.tomorrow");
  return `${used} · ${later}`;
};

const clipboardRuntime = Atom.runtime((get) => get(SettingsAtoms.clipboard));

export const copyLink = clipboardRuntime.fn((link: string) =>
  Effect.gen(function* () {
    const clipboard = yield* Clipboard.Clipboard;
    yield* clipboard.writeString(link);
  }),
);

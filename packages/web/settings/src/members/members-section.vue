<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import { injectRegistry, useAtom, useAtomSet, useAtomValue } from "@effect/atom-vue";
import type * as Members from "@seelater/contracts-api/members";
import type * as Invite from "@seelater/contracts-domain/invite";
import * as PageOrigin from "@seelater/web-platform/page-origin";
import Button from "@seelater/web-ui/button";
import ErrorState from "@seelater/web-ui/error-state";
import ListRow from "@seelater/web-ui/list-row";
import ListRowSkeleton from "@seelater/web-ui/list-row-skeleton";
import ListRowTitle from "@seelater/web-ui/list-row-title";
import SectionHeader from "@seelater/web-ui/section-header";
import { useDelayedLoading, useRevealed } from "@seelater/web-ui/use-delayed-loading";
import * as DateTime from "effect/DateTime";
import * as Exit from "effect/Exit";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import * as Atom from "effect/reactivity/Atom";
import { computed, ref, watchEffect } from "vue";
import { useRouter } from "vue-router";
import * as SettingsRows from "../settings-rows.ts";
import ConfirmDialog from "./confirm-dialog.vue";
import InviteLinkDialog from "./invite-link-dialog.vue";
import * as MembersAtoms from "./members-atoms.ts";

const i18n = useI18n();

const account = useAtomValue(() => MembersAtoms.profile);
const me = computed(() => (AsyncResult.isSuccess(account.value) ? account.value.value : undefined));
const isOwner = computed(() => me.value?.role === "owner");
const router = useRouter();
watchEffect(() => {
  if (me.value !== undefined && !isOwner.value) void router.replace({ name: "settings" });
});

const noMembers = Atom.make(AsyncResult.initial<ReadonlyArray<Members.Member>>());
const noInvites = Atom.make(AsyncResult.initial<ReadonlyArray<Invite.Invite>>());
const members = useAtomValue(() => (isOwner.value ? MembersAtoms.members : noMembers));
const invites = useAtomValue(() => (isOwner.value ? MembersAtoms.invites : noInvites));

const loaded = computed(
  () => AsyncResult.isSuccess(members.value) && AsyncResult.isSuccess(invites.value),
);
const loadFailed = computed(
  () =>
    AsyncResult.isFailure(account.value) ||
    AsyncResult.isFailure(members.value) ||
    AsyncResult.isFailure(invites.value),
);
const loading = useDelayedLoading(() => !loaded.value && !loadFailed.value);
const revealed = useRevealed(loading);
const registry = injectRegistry();
const retry = () => {
  registry.refresh(MembersAtoms.profile);
  registry.refresh(MembersAtoms.members);
  registry.refresh(MembersAtoms.invites);
};

const now = DateTime.nowUnsafe();
const people = computed(() => (AsyncResult.isSuccess(members.value) ? members.value.value : []));
const pending = computed(() =>
  AsyncResult.isSuccess(invites.value) ? MembersAtoms.openInvites(invites.value.value, now) : [],
);
const links = (count: number) => i18n.t("settings.links", { count });

const [created, create] = useAtom(() => MembersAtoms.createInvite);
const creating = computed(() => created.value.waiting);
const createError = computed(() =>
  AsyncResult.isFailure(created.value) ? i18n.t("settings.members.createFailed") : undefined,
);
const link = computed(() =>
  AsyncResult.isSuccess(created.value) && !created.value.waiting
    ? MembersAtoms.inviteLink(PageOrigin.pageOrigin(), created.value.value.token)
    : undefined,
);
const copy = useAtomSet(() => MembersAtoms.copyLink, { mode: "promiseExit" });
const copyState = ref<"idle" | "copied" | "failed">("idle");
const copyLink = async () => {
  if (link.value === undefined) return;
  copyState.value = Exit.isSuccess(await copy(link.value)) ? "copied" : "failed";
};
const dismissLink = () => {
  create(Atom.Reset);
  copyState.value = "idle";
};

const remove = useAtomSet(() => MembersAtoms.removeMember, { mode: "promiseExit" });
const revoke = useAtomSet(() => MembersAtoms.revokeInvite, { mode: "promiseExit" });
type Asking =
  | { readonly kind: "member"; readonly member: Members.Member }
  | { readonly kind: "invite"; readonly invite: Invite.Invite };
const asking = ref<Asking>();
const busy = ref(false);
const failed = ref<string>();
const ask = (value: Asking) => {
  failed.value = undefined;
  asking.value = value;
};
const confirm = async () => {
  const value = asking.value;
  if (value === undefined) return;
  busy.value = true;
  const exit =
    value.kind === "member" ? await remove(value.member.id) : await revoke(value.invite.id);
  busy.value = false;
  if (Exit.isSuccess(exit)) asking.value = undefined;
  else {
    failed.value =
      value.kind === "member"
        ? i18n.t("settings.members.removeFailed")
        : i18n.t("settings.members.revokeFailed");
  }
};
const dialog = computed(() => {
  const value = asking.value;
  if (value === undefined) return undefined;
  return value.kind === "member"
    ? {
        title: i18n.t("settings.members.removeTitle", { name: value.member.displayName }),
        description: i18n.t("settings.members.removeDescription", {
          name: value.member.displayName,
          links: links(value.member.links),
        }),
        action: i18n.t("settings.members.removeAction"),
        pendingAction: i18n.t("settings.removing"),
      }
    : {
        title: i18n.t("settings.members.revokeTitle"),
        description: i18n.t("settings.members.revokeDescription"),
        action: i18n.t("settings.revoke"),
        pendingAction: i18n.t("settings.revoking"),
      };
});
</script>

<template>
  <section
    v-if="me === undefined || isOwner"
    :aria-label="i18n.t('settings.section.members')"
    class="flex flex-col gap-1"
    data-test="members"
  >
    <SectionHeader
      :title="i18n.t('settings.members.people')"
      v-bind="loaded ? { count: people.length } : {}"
    />
    <p v-if="createError" role="alert" class="text-body text-destructive">{{ createError }}</p>
    <ErrorState v-if="loadFailed" :title="i18n.t('settings.members.loadFailed')" @retry="retry" />
    <ul
      v-else-if="!loaded"
      aria-busy="true"
      :data-state="loading ? 'loading' : undefined"
      :class="loading ? undefined : 'invisible'"
    >
      <ListRowSkeleton v-for="n in 2" :key="n" as="li" trailing :index="n" />
    </ul>
    <ul v-else :class="revealed && 'content-in'">
      <ListRow v-for="member in people" :key="member.id" as="li" data-test="member">
        <template #title>
          <ListRowTitle v-bind="{ 'data-test': 'member-name' }">{{
            member.displayName
          }}</ListRowTitle>
        </template>
        <template #meta>
          <span>{{
            i18n.t(member.role === "owner" ? "settings.role.owner" : "settings.role.member")
          }}</span>
          <span>{{ links(member.links) }}</span>
          <span>{{
            i18n.t("settings.joined", { date: SettingsRows.formatDate(member.createdAt) })
          }}</span>
        </template>
        <template v-if="member.role !== 'owner'" #trailing>
          <Button as-child variant="ghost" size="sm">
            <button
              type="button"
              data-test="remove-member"
              @click="ask({ kind: 'member', member })"
            >
              {{ i18n.t("settings.remove") }}
            </button>
          </Button>
        </template>
      </ListRow>
      <ListRow v-for="invite in pending" :key="invite.id" as="li" data-test="invite">
        <template #title>
          <ListRowTitle>{{ i18n.t("settings.members.inviteLink") }}</ListRowTitle>
        </template>
        <template #meta>
          <span>{{ i18n.t("settings.members.notUsed") }}</span>
          <span>{{
            i18n.t("settings.created", { date: SettingsRows.formatDate(invite.createdAt) })
          }}</span>
          <span>{{ MembersAtoms.formatExpiry(invite.expiresAt, now, i18n) }}</span>
        </template>
        <template #trailing>
          <Button as-child variant="ghost" size="sm">
            <button
              type="button"
              data-test="revoke-invite"
              @click="ask({ kind: 'invite', invite })"
            >
              {{ i18n.t("settings.revoke") }}
            </button>
          </Button>
        </template>
      </ListRow>
      <ListRow as="li">
        <template #title>
          <ListRowTitle>{{ i18n.t("settings.members.inviteSomeone") }}</ListRowTitle>
        </template>
        <template #meta>
          <span>{{ i18n.t("settings.members.inviteHint") }}</span>
        </template>
        <template #trailing>
          <Button as-child variant="ghost" size="sm">
            <button
              type="button"
              data-test="create-invite"
              :disabled="creating"
              @click="create(undefined)"
            >
              {{ i18n.t("settings.members.newInvite") }}
            </button>
          </Button>
        </template>
      </ListRow>
    </ul>

    <InviteLinkDialog :link="link" :copy="copyState" @copy="copyLink" @dismiss="dismissLink" />
    <ConfirmDialog
      :open="dialog !== undefined"
      :title="dialog?.title ?? ''"
      :description="dialog?.description ?? ''"
      :action="dialog?.action ?? ''"
      :pending-action="dialog?.pendingAction ?? ''"
      :pending="busy"
      :error="failed"
      @confirm="confirm"
      @cancel="asking = undefined"
    />
  </section>
</template>

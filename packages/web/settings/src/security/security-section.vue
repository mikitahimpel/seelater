<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import { useAtom, useAtomSet, useAtomValue } from "@effect/atom-vue";
import type * as SignIn from "@seelater/contracts-domain/sign-in";
import Button from "@seelater/web-ui/button";
import ListRow from "@seelater/web-ui/list-row";
import ListRowTitle from "@seelater/web-ui/list-row-title";
import SectionHeader from "@seelater/web-ui/section-header";
import * as Exit from "effect/Exit";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import { computed, ref } from "vue";
import { useRoute } from "vue-router";
import ConfirmDialog from "../members/confirm-dialog.vue";
import * as SettingsRows from "../settings-rows.ts";
import * as SecurityAtoms from "./security-atoms.ts";

const i18n = useI18n();

const result = useAtomValue(() => SecurityAtoms.methods);
const methods = computed(() =>
  AsyncResult.isSuccess(result.value) ? result.value.value : undefined,
);
const total = computed(() => (methods.value ? SecurityAtoms.count(methods.value) : 0));
const lastOne = computed(() => total.value <= 1);
const hasGoogle = computed(() => methods.value?.accounts.some((a) => a.provider === "google"));
const providerNames: Record<SignIn.AccountProvider, string> = { google: "Google" };
const providerName = (provider: SignIn.AccountProvider) => providerNames[provider];

const route = useRoute();
const linkError = computed(() =>
  route.query["signin"] === "google_taken"
    ? i18n.t("auth.google.taken")
    : route.query["signin"] !== undefined
      ? i18n.t("settings.security.googleFailed")
      : undefined,
);

const [added, add] = useAtom(() => SecurityAtoms.addPasskey);
const adding = computed(() => added.value.waiting);
const addText = computed(() => {
  if (!AsyncResult.isSuccess(added.value)) return undefined;
  switch (added.value.value) {
    case "exists":
      return i18n.t("settings.security.exists");
    case "unsupported":
      return i18n.t("settings.security.unsupported");
    case "failed":
      return i18n.t("settings.security.addFailed");
    default:
      return undefined;
  }
});

const [googleLink, linkGoogle] = useAtom(() => SecurityAtoms.linkGoogle);
const linkText = computed(() =>
  AsyncResult.isFailure(googleLink.value) ? i18n.t("settings.security.linkFailed") : undefined,
);

const removePasskey = useAtomSet(() => SecurityAtoms.removePasskey, { mode: "promiseExit" });
const removeAccount = useAtomSet(() => SecurityAtoms.removeAccount, { mode: "promiseExit" });
type Asking =
  | { readonly kind: "passkey"; readonly passkey: SignIn.Passkey }
  | { readonly kind: "account"; readonly account: SignIn.LinkedAccount };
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
    value.kind === "passkey"
      ? await removePasskey(value.passkey.id)
      : await removeAccount(value.account.id);
  busy.value = false;
  if (Exit.isSuccess(exit)) asking.value = undefined;
  else failed.value = i18n.t("settings.security.removeFailed");
};
const dialog = computed(() => {
  const value = asking.value;
  if (value === undefined) return undefined;
  return value.kind === "passkey"
    ? {
        title: i18n.t("settings.security.removePasskeyTitle", { name: value.passkey.name }),
        description: i18n.t("settings.security.removePasskeyDescription"),
      }
    : {
        title: i18n.t("settings.security.unlinkTitle", {
          provider: providerName(value.account.provider),
        }),
        description: i18n.t("settings.security.unlinkDescription", {
          account: value.account.label ?? i18n.t("settings.security.thisAccount"),
        }),
      };
});
</script>

<template>
  <section
    v-if="methods"
    id="security"
    :aria-label="i18n.t('settings.security.title')"
    class="flex flex-col gap-1"
    data-test="security"
  >
    <SectionHeader :title="i18n.t('settings.security.title')" :count="total" />
    <p v-if="linkError ?? addText ?? linkText" role="alert" class="text-body text-destructive">
      {{ linkError ?? addText ?? linkText }}
    </p>
    <ul>
      <ListRow v-for="passkey in methods.passkeys" :key="passkey.id" as="li" data-test="passkey">
        <template #title>
          <ListRowTitle>{{ passkey.name }}</ListRowTitle>
        </template>
        <template #meta>
          <span>{{
            i18n.t(passkey.synced ? "settings.security.synced" : "settings.security.oneDevice")
          }}</span>
          <span>{{
            i18n.t("settings.security.added", { date: SettingsRows.formatDate(passkey.createdAt) })
          }}</span>
          <span v-if="passkey.lastUsedAt">{{
            i18n.t("settings.security.lastUsed", {
              date: SettingsRows.formatDate(passkey.lastUsedAt),
            })
          }}</span>
        </template>
        <template #trailing>
          <Button as-child variant="ghost" size="sm">
            <button
              type="button"
              data-test="remove-passkey"
              :disabled="lastOne"
              :title="lastOne ? i18n.t('settings.security.onlyWay') : undefined"
              @click="ask({ kind: 'passkey', passkey })"
            >
              {{ i18n.t("settings.remove") }}
            </button>
          </Button>
        </template>
      </ListRow>
      <ListRow v-for="account in methods.accounts" :key="account.id" as="li" data-test="account">
        <template #title>
          <ListRowTitle>{{ providerName(account.provider) }}</ListRowTitle>
        </template>
        <template #meta>
          <span v-if="account.label">{{ account.label }}</span>
          <span>{{
            i18n.t("settings.security.linked", { date: SettingsRows.formatDate(account.linkedAt) })
          }}</span>
        </template>
        <template #trailing>
          <Button as-child variant="ghost" size="sm">
            <button
              type="button"
              data-test="remove-account"
              :disabled="lastOne"
              :title="lastOne ? i18n.t('settings.security.onlyWay') : undefined"
              @click="ask({ kind: 'account', account })"
            >
              {{ i18n.t("settings.security.unlink") }}
            </button>
          </Button>
        </template>
      </ListRow>
      <ListRow as="li">
        <template #title>
          <ListRowTitle>{{ i18n.t("settings.security.addWay") }}</ListRowTitle>
        </template>
        <template #meta>
          <span>{{ i18n.t("settings.security.addHint") }}</span>
        </template>
        <template #trailing>
          <div class="flex gap-2">
            <Button as-child variant="ghost" size="sm">
              <button type="button" data-test="add-passkey" :disabled="adding" @click="add()">
                {{ i18n.t("settings.security.addPasskey") }}
              </button>
            </Button>
            <Button
              v-if="methods.providers.google && !hasGoogle"
              as-child
              variant="ghost"
              size="sm"
            >
              <button type="button" data-test="link-google" @click="linkGoogle()">
                {{ i18n.t("settings.security.linkGoogle") }}
              </button>
            </Button>
          </div>
        </template>
      </ListRow>
    </ul>

    <ConfirmDialog
      :open="dialog !== undefined"
      :title="dialog?.title ?? ''"
      :description="dialog?.description ?? ''"
      :action="i18n.t('settings.remove')"
      :pending-action="i18n.t('settings.removing')"
      :pending="busy"
      :error="failed"
      @confirm="confirm"
      @cancel="asking = undefined"
    />
  </section>
</template>

<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import { injectRegistry, useAtomSet, useAtomValue } from "@effect/atom-vue";
import Button from "@seelater/web-ui/button";
import ErrorState from "@seelater/web-ui/error-state";
import ListRow from "@seelater/web-ui/list-row";
import ListRowSkeleton from "@seelater/web-ui/list-row-skeleton";
import ListRowTitle from "@seelater/web-ui/list-row-title";
import SectionHeader from "@seelater/web-ui/section-header";
import { useDelayedLoading, useRevealed } from "@seelater/web-ui/use-delayed-loading";
import * as Exit from "effect/Exit";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import { computed, ref } from "vue";
import RevokeTokenDialog from "../revoke-token-dialog.vue";
import * as SettingsAtoms from "../settings-atoms.ts";
import * as SettingsRows from "../settings-rows.ts";

const i18n = useI18n();

const registry = injectRegistry();
const rows = useAtomValue(() => SettingsAtoms.rows);
const loading = useDelayedLoading(() => AsyncResult.isInitial(rows.value));
const revealed = useRevealed(loading);
const retry = () => SettingsAtoms.refresh(registry);
const count = computed(() =>
  AsyncResult.isSuccess(rows.value) ? { count: rows.value.value.tokens.length } : {},
);

const revoke = useAtomSet(() => SettingsAtoms.revokeToken, { mode: "promiseExit" });
const revoking = ref<SettingsRows.TokenRow>();
const revokePending = ref(false);
const revokeError = ref<string>();
const askRevoke = (row: SettingsRows.TokenRow) => {
  revokeError.value = undefined;
  revoking.value = row;
};
const confirmRevoke = async () => {
  if (revoking.value === undefined) return;
  revokePending.value = true;
  const exit = await revoke(revoking.value.token.id);
  revokePending.value = false;
  if (Exit.isSuccess(exit)) revoking.value = undefined;
  else revokeError.value = i18n.t("settings.tokens.revokeFailed");
};
</script>

<template>
  <section
    :aria-label="i18n.t('settings.tokens.title')"
    class="flex flex-col gap-1"
    data-test="tokens"
  >
    <SectionHeader :title="i18n.t('settings.tokens.title')" v-bind="count" />

    <ul
      v-if="loading || AsyncResult.isInitial(rows)"
      aria-busy="true"
      :data-state="loading ? 'loading' : undefined"
      :class="loading ? undefined : 'invisible'"
    >
      <ListRowSkeleton v-for="n in 2" :key="n" as="li" trailing :index="n" />
    </ul>
    <ErrorState
      v-else-if="AsyncResult.isFailure(rows)"
      :title="i18n.t('settings.tokens.loadFailed')"
      @retry="retry"
    />
    <ul v-else-if="rows.value.tokens.length === 0">
      <ListRow as="li" data-test="no-tokens">
        <template #title>
          <ListRowTitle muted>{{ i18n.t("settings.tokens.none") }}</ListRowTitle>
        </template>
      </ListRow>
    </ul>
    <ul v-else :class="revealed && 'content-in'">
      <ListRow v-for="row in rows.value.tokens" :key="row.token.id" as="li" data-test="token">
        <template #title>
          <ListRowTitle :muted="row.token.revokedAt !== null">{{
            row.label ?? i18n.t("settings.tokens.unknownDevice")
          }}</ListRowTitle>
        </template>
        <template #meta>
          <span>{{
            i18n.t("settings.created", { date: SettingsRows.formatDate(row.token.createdAt) })
          }}</span>
          <span v-if="row.token.revokedAt !== null" data-test="revoked">
            {{ i18n.t("settings.revoked", { date: SettingsRows.formatDate(row.token.revokedAt) }) }}
          </span>
        </template>
        <template v-if="row.token.revokedAt === null" #trailing>
          <Button as-child variant="ghost" size="sm">
            <button type="button" data-test="revoke-token" @click="askRevoke(row)">
              {{ i18n.t("settings.revoke") }}
            </button>
          </Button>
        </template>
      </ListRow>
    </ul>

    <RevokeTokenDialog
      :device-name="revoking ? (revoking.label ?? i18n.t('settings.tokens.thisDevice')) : undefined"
      :pending="revokePending"
      :error="revokeError"
      @confirm="confirmRevoke"
      @cancel="revoking = undefined"
    />
  </section>
</template>

<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import { injectRegistry, useAtomValue } from "@effect/atom-vue";
import ErrorState from "@seelater/web-ui/error-state";
import ListRow from "@seelater/web-ui/list-row";
import ListRowSkeleton from "@seelater/web-ui/list-row-skeleton";
import ListRowTitle from "@seelater/web-ui/list-row-title";
import SectionHeader from "@seelater/web-ui/section-header";
import { useDelayedLoading, useRevealed } from "@seelater/web-ui/use-delayed-loading";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import { computed } from "vue";
import * as MembersAtoms from "../members/members-atoms.ts";
import * as SettingsRows from "../settings-rows.ts";
import SecuritySection from "../security/security-section.vue";

const i18n = useI18n();

const account = useAtomValue(() => MembersAtoms.account);
const me = computed(() => (AsyncResult.isSuccess(account.value) ? account.value.value : undefined));
const loading = useDelayedLoading(() => AsyncResult.isInitial(account.value));
const revealed = useRevealed(loading);
const registry = injectRegistry();
const retry = () => registry.refresh(MembersAtoms.account);
const notice = computed(() =>
  me.value === undefined ? undefined : MembersAtoms.quotaNotice(me.value.ai, i18n),
);
</script>

<template>
  <section
    :aria-label="i18n.t('settings.section.account')"
    class="flex flex-col gap-1"
    data-test="account"
  >
    <SectionHeader :title="i18n.t('settings.account.profile')" />
    <ErrorState
      v-if="AsyncResult.isFailure(account)"
      :title="i18n.t('settings.account.loadFailed')"
      @retry="retry"
    />
    <ul
      v-else-if="me === undefined"
      aria-busy="true"
      :data-state="loading ? 'loading' : undefined"
      :class="loading ? undefined : 'invisible'"
    >
      <ListRowSkeleton as="li" />
    </ul>
    <ul v-else :class="revealed && 'content-in'">
      <ListRow as="li" data-test="profile">
        <template #title>
          <ListRowTitle v-bind="{ 'data-test': 'display-name' }">{{ me.displayName }}</ListRowTitle>
        </template>
        <template #meta>
          <span>{{
            i18n.t(me.role === "owner" ? "settings.role.owner" : "settings.role.member")
          }}</span>
          <span>{{
            i18n.t("settings.joined", { date: SettingsRows.formatDate(me.createdAt) })
          }}</span>
        </template>
      </ListRow>
      <ListRow v-if="notice" as="li" data-test="ai-quota">
        <template #title>
          <ListRowTitle muted>{{ notice }}</ListRowTitle>
        </template>
      </ListRow>
    </ul>
  </section>

  <SecuritySection />
</template>

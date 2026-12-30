<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import { useAtomValue } from "@effect/atom-vue";
import { ArrowLeft } from "@lucide/vue";
import Button from "@seelater/web-ui/button";
import PageHeader from "@seelater/web-ui/page-header";
import SectionLayout from "@seelater/web-ui/section-layout";
import SectionNav from "@seelater/web-ui/section-nav";
import SectionNavItem from "@seelater/web-ui/section-nav-item";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import { computed } from "vue";
import { RouterLink, RouterView, useRoute } from "vue-router";
import * as MembersAtoms from "./members/members-atoms.ts";
import * as SettingsSections from "./settings-sections.ts";

const i18n = useI18n();

const route = useRoute();
const account = useAtomValue(() => MembersAtoms.profile);
const role = computed(() =>
  AsyncResult.isSuccess(account.value) ? account.value.value.role : undefined,
);

const atList = computed(() => route.name === "settings");
const current = computed(() => (atList.value ? SettingsSections.account.name : route.name));
const sectionTitle = computed(() => {
  if (atList.value) return undefined;
  const section = SettingsSections.all.find((candidate) => candidate.name === route.name);
  return section === undefined ? undefined : i18n.t(section.title);
});

const shown = (section: SettingsSections.Section) => !section.ownerOnly || role.value !== "member";
const pending = (section: SettingsSections.Section) =>
  section.ownerOnly && role.value === undefined;
</script>

<template>
  <div class="flex flex-col gap-6">
    <Button v-if="!atList" variant="secondary" size="sm" class="self-start sm:hidden" as-child>
      <RouterLink :to="{ name: 'settings' }" data-action="back">
        <ArrowLeft aria-hidden="true" /> {{ i18n.t("settings.allSettings") }}
      </RouterLink>
    </Button>

    <PageHeader :title="i18n.t('settings.title')" :phone-title="sectionTitle" />

    <SectionLayout :phone="atList ? 'nav' : 'section'">
      <template #nav>
        <SectionNav :label="i18n.t('settings.sections')">
          <template v-for="section in SettingsSections.all" :key="section.name">
            <RouterLink
              v-if="shown(section)"
              v-slot="{ href, navigate }"
              :to="{ name: section.name }"
              custom
            >
              <SectionNavItem
                :href="href"
                :active="current === section.name"
                :placeholder="pending(section)"
                v-bind="{ 'data-section': section.path }"
                @click="navigate"
              >
                {{ i18n.t(section.title) }}
              </SectionNavItem>
            </RouterLink>
          </template>
        </SectionNav>
      </template>
      <RouterView />
    </SectionLayout>
  </div>
</template>

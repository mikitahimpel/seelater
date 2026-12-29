<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import * as AtomVue from "@effect/atom-vue";
import type * as Link from "@seelater/contracts-domain/link";
import MediaRow from "@seelater/web-ui/media-row";
import MediaRowTitle from "@seelater/web-ui/media-row-title";
import MediaThumb from "@seelater/web-ui/media-thumb";
import SectionHeader from "@seelater/web-ui/section-header";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import * as Atom from "effect/reactivity/Atom";
import { computed } from "vue";
import { RouterLink } from "vue-router";
import * as LinkDisplay from "../link-display.ts";
import * as LinksAtoms from "../links-atoms.ts";

const i18n = useI18n();

const props = defineProps<{ link: Link.Link }>();

type Similar = Atom.Atom<AsyncResult.AsyncResult<ReadonlyArray<Link.Link>, unknown>>;
const none: Similar = Atom.make(AsyncResult.initial<ReadonlyArray<Link.Link>, unknown>());
const result = AtomVue.useAtomValue((): Similar => LinksAtoms.similarTo(props.link) ?? none);
const links = computed(() => (AsyncResult.isSuccess(result.value) ? result.value.value : []));
</script>

<template>
  <section v-if="links.length > 0" class="flex flex-col gap-2" data-slot="similar-links">
    <SectionHeader :title="i18n.t('links.similar.title')" />
    <ul class="flex flex-col">
      <MediaRow v-for="similar in links" :key="similar.id" as="li" data-slot="similar-link">
        <template #thumb>
          <MediaThumb :src="LinkDisplay.image(similar)" :url="similar.url" :cover="similar.cover" />
        </template>
        <template #title>
          <MediaRowTitle as-child :stretch="false">
            <RouterLink :to="{ name: 'link-details', params: { id: similar.id } }">{{
              LinkDisplay.rowTitle(similar, i18n)
            }}</RouterLink>
          </MediaRowTitle>
        </template>
        <template #meta>
          <span>{{ LinkDisplay.domain(similar) }}</span>
        </template>
        <template #summary>{{ LinkDisplay.rowSummary(similar, i18n) }}</template>
      </MediaRow>
    </ul>
  </section>
</template>

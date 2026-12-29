<script setup lang="ts">
import type * as Catalogs from "@seelater/web-i18n/catalogs";
import { useI18n } from "@seelater/web-i18n/i18n";
import * as AtomVue from "@effect/atom-vue";
import { TriangleAlert } from "@lucide/vue";
import Button from "@seelater/web-ui/button";
import EmptyState from "@seelater/web-ui/empty-state";
import MediaRow from "@seelater/web-ui/media-row";
import MediaRowTitle from "@seelater/web-ui/media-row-title";
import MediaThumb from "@seelater/web-ui/media-thumb";
import PageHeader from "@seelater/web-ui/page-header";
import type * as Link from "@seelater/contracts-domain/link";
import * as Exit from "effect/Exit";
import * as Option from "effect/Option";
import { onMounted, ref } from "vue";
import { RouterLink, useRoute, useRouter } from "vue-router";
import * as LinkDisplay from "../link-display.ts";
import * as LinksAtoms from "../links-atoms.ts";
import * as SaveRequest from "./save-request.ts";

const i18n = useI18n();

const route = useRoute();
const router = useRouter();
const save = AtomVue.useAtomSet(() => LinksAtoms.saveRequested, { mode: "promiseExit" });

type View =
  | { readonly state: "saving" }
  | {
      readonly state: "saved";
      readonly title: string;
      readonly host: string;
      readonly link: Link.Link;
      readonly fresh: boolean;
    }
  | { readonly state: "undone"; readonly host: string }
  | { readonly state: "invalid" }
  | { readonly state: "failed"; readonly message: Catalogs.MessageKey };

const view = ref<View>({ state: "saving" });

const host = (url: string) => {
  try {
    return new URL(url).host;
  } catch {
    return url;
  }
};

onMounted(async () => {
  const request = SaveRequest.parse(route.fullPath);
  if (request === undefined) {
    view.value = { state: "invalid" };
    return;
  }
  const exit = await save(request);
  view.value = Exit.isSuccess(exit)
    ? {
        state: "saved",
        title: exit.value.title ?? request.title ?? host(request.url),
        host: host(exit.value.url),
        link: exit.value,
        fresh: exit.value.created,
      }
    : {
        state: "failed",
        message: Option.exists(Exit.findErrorOption(exit), (error) => error._tag === "RateLimited")
          ? "links.save.rateLimited"
          : "links.save.failed",
      };
});

const remove = AtomVue.useAtomSet(() => LinksAtoms.remove, { mode: "promiseExit" });
const undoing = ref(false);
const undoError = ref<Catalogs.MessageKey>();
const undo = async () => {
  const current = view.value;
  if (current.state !== "saved" || undoing.value) return;
  undoing.value = true;
  undoError.value = undefined;
  const exit = await remove(current.link.id);
  undoing.value = false;
  if (Exit.isSuccess(exit)) view.value = { state: "undone", host: current.host };
  else undoError.value = "links.save.undoFailed";
};

const back = () =>
  router.options.history.state["back"] == null ? router.push({ name: "links" }) : router.back();
</script>

<template>
  <section class="flex flex-col gap-6" aria-live="polite">
    <div v-if="view.state === 'saving'" aria-busy="true">
      <EmptyState :title="i18n.t('links.save.saving')" />
    </div>
    <template v-else-if="view.state === 'saved'">
      <PageHeader :title="i18n.t(view.fresh ? 'links.save.saved' : 'links.save.alreadySaved')" />
      <ul class="flex flex-col">
        <MediaRow as="li" data-slot="saved-link">
          <template #thumb>
            <MediaThumb
              :src="LinkDisplay.image(view.link)"
              :url="view.link.url"
              :cover="view.link.cover"
              :video="view.link.type === 'video'"
            />
          </template>
          <template #title>
            <MediaRowTitle as-child>
              <RouterLink
                :to="{ name: 'link-details', params: { id: view.link.id } }"
                :title="view.title"
              >
                {{ view.title }}
              </RouterLink>
            </MediaRowTitle>
          </template>
          <template #meta>
            <span>{{ view.host }}</span>
            <span v-if="view.link.author !== null" data-shrink="">{{ view.link.author }}</span>
          </template>
          <template #summary>{{ view.link.summary ?? "" }}</template>
        </MediaRow>
      </ul>
      <p v-if="undoError" role="alert" class="text-meta text-destructive">
        {{ i18n.t(undoError) }}
      </p>
      <div class="flex flex-wrap gap-2">
        <Button as-child variant="primary">
          <button type="button" data-action="back" @click="back">
            {{ i18n.t("links.save.back") }}
          </button>
        </Button>
        <Button v-if="view.fresh" as-child>
          <button type="button" data-action="undo" :disabled="undoing" @click="undo">
            {{ i18n.t(undoing ? "links.save.removing" : "links.save.undo") }}
          </button>
        </Button>
        <Button as-child>
          <RouterLink :to="{ name: 'links' }">{{ i18n.t("links.openInbox") }}</RouterLink>
        </Button>
      </div>
    </template>
    <EmptyState
      v-else-if="view.state === 'undone'"
      :title="i18n.t('links.save.removed')"
      :description="view.host"
    >
      <template #action>
        <Button as-child variant="primary">
          <button type="button" data-action="back" @click="back">
            {{ i18n.t("links.save.back") }}
          </button>
        </Button>
      </template>
    </EmptyState>
    <div v-else role="alert">
      <EmptyState
        :title="i18n.t(view.state === 'invalid' ? 'links.save.nothing' : 'links.save.notSaved')"
        :description="
          i18n.t(view.state === 'invalid' ? 'links.save.nothingDescription' : view.message)
        "
      >
        <template #icon><TriangleAlert aria-hidden="true" /></template>
        <template #action>
          <Button as-child variant="primary">
            <button type="button" data-action="back" @click="back">
              {{ i18n.t("links.save.back") }}
            </button>
          </Button>
        </template>
      </EmptyState>
    </div>
  </section>
</template>

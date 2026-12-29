<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import * as AtomVue from "@effect/atom-vue";
import { ArrowLeft, ExternalLink, MessageSquareOff } from "@lucide/vue";
import type * as Link from "@seelater/contracts-domain/link";
import Badge from "@seelater/web-ui/badge";
import Button from "@seelater/web-ui/button";
import Disclosure from "@seelater/web-ui/disclosure";
import EmptyState from "@seelater/web-ui/empty-state";
import ErrorState from "@seelater/web-ui/error-state";
import MediaHero from "@seelater/web-ui/media-hero";
import MetaLine from "@seelater/web-ui/meta-line";
import PostByline from "@seelater/web-ui/post-byline";
import PostCard from "@seelater/web-ui/post-card";
import PostMedia from "@seelater/web-ui/post-media";
import PostText from "@seelater/web-ui/post-text";
import Skeleton from "@seelater/web-ui/skeleton";
import SpaceChip from "@seelater/web-ui/space-chip";
import TagChip from "@seelater/web-ui/tag-chip";
import Toaster from "@seelater/web-ui/toaster";
import { useDelayedLoading, useRevealed } from "@seelater/web-ui/use-delayed-loading";
import * as DateTime from "effect/DateTime";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import { computed, ref, watch } from "vue";
import { RouterLink, useRoute, useRouter } from "vue-router";
import LinkDeleteButton from "../link-delete-button.vue";
import type * as Catalogs from "@seelater/web-i18n/catalogs";
import * as LinkDisplay from "../link-display.ts";
import * as LinksAtoms from "../links-atoms.ts";
import * as PostDisplay from "../post-display.ts";
import CopyButton from "./copy-button.vue";
import * as LinkBack from "./link-back.ts";
import LinkDetailsActions from "./link-details-actions.vue";
import SimilarLinks from "./similar-links.vue";
import * as YoutubeEmbed from "./youtube-embed.ts";

const i18n = useI18n();

const registry = AtomVue.injectRegistry();
const route = useRoute();
const router = useRouter();

const details = () => LinksAtoms.details(String(route.params.id) as Link.LinkId);
const result = AtomVue.useAtomValue(details);

const view = computed(() =>
  AsyncResult.match(result.value, {
    onInitial: () => ({ state: "loading" as const }),
    onFailure: (failure) =>
      failure.cause.reasons.some(
        (reason) => reason._tag === "Fail" && reason.error._tag === "NotFound",
      )
        ? { state: "missing" as const }
        : { state: "error" as const },
    onSuccess: ({ value }) => ({ state: "link" as const, link: value, now: DateTime.nowUnsafe() }),
  }),
);

const loading = useDelayedLoading(() => view.value.state === "loading");
const revealed = useRevealed(loading);
const retry = () => registry.refresh(details());

const back = LinkBack.from(router);

const devices = AtomVue.useAtomValue(() => LinksAtoms.devices);
const deviceName = (link: Link.Link) =>
  link.sourceDeviceId === null || !AsyncResult.isSuccess(devices.value)
    ? undefined
    : devices.value.value.find((device) => device.id === link.sourceDeviceId)?.name;

const kind = (link: Link.Link) =>
  [
    link.post !== undefined
      ? "links.type.post"
      : link.type === null
        ? undefined
        : LinkDisplay.typeLabels[link.type],
    statusLabels[link.status],
  ]
    .flatMap((part) => (part === undefined ? [] : [i18n.t(part)]))
    .join(" · ");
const statusLabels: Readonly<Record<Link.LinkStatus, Catalogs.MessageKey>> = {
  new: "links.status.new",
  seen: "links.status.seen",
  done: "links.status.done",
};

const summary = (link: Link.Link) =>
  link.summary !== null && link.summary.trim() === PostDisplay.available(link)?.text.trim()
    ? null
    : link.summary;

const formatDate = (date: DateTime.Utc) =>
  DateTime.format(DateTime.setZone(date, DateTime.zoneMakeLocal()), {
    dateStyle: "medium",
    timeStyle: "short",
    locale: i18n.language,
  });

const markOpened = AtomVue.useAtomSet(() => LinksAtoms.markOpened);
const markedOpened = new Set<Link.LinkId>();
const open = (link: Link.Link) => {
  if (markedOpened.has(link.id)) return;
  markedOpened.add(link.id);
  markOpened(link);
};
watch(
  () => (view.value.state === "link" ? view.value.link : undefined),
  (link) => {
    if (link !== undefined && link.status === "new") open(link);
  },
  { immediate: true },
);

const linkToasts = AtomVue.useAtomValue(() => LinksAtoms.toasts);
const toasts = computed(() => LinksAtoms.toastMessages(linkToasts.value, i18n));
const dismiss = (id: string) => LinksAtoms.dismissToast(registry, id);
const undoDone = AtomVue.useAtomSet(() => LinksAtoms.undoDone);
const undo = (toastId: string) => {
  const id = LinksAtoms.undoTarget(toastId);
  if (id !== undefined) undoDone(id);
};

const openAnchor = ref<HTMLAnchorElement>();
const openFromKey = () => openAnchor.value?.click();

const deleteFailed = ref(false);
const leave = () => (back.history ? router.back() : void router.replace({ name: "links" }));
</script>

<template>
  <section class="flex flex-col gap-6">
    <Button variant="secondary" size="sm" class="self-start" as-child>
      <button v-if="back.history" type="button" data-action="back" @click="router.back()">
        <ArrowLeft aria-hidden="true" /> {{ i18n.t(back.label) }}
      </button>
      <RouterLink v-else :to="{ name: 'links' }" data-action="back">
        <ArrowLeft aria-hidden="true" /> {{ i18n.t(back.label) }}
      </RouterLink>
    </Button>

    <div v-if="loading" class="flex max-w-3xl flex-col gap-6" aria-busy="true" data-state="loading">
      <Skeleton shape="hero" />
      <div class="flex flex-col gap-3">
        <Skeleton shape="badge" />
        <Skeleton shape="title" class="w-2/3" />
        <div class="flex flex-wrap items-center justify-between gap-x-6 gap-y-4">
          <Skeleton class="w-1/3" />
          <Skeleton shape="control" class="w-[96px] max-sm:w-full" />
        </div>
      </div>
      <div class="flex max-w-[65ch] flex-col">
        <Skeleton v-for="n in 3" :key="n" shape="prose" :class="n === 3 ? 'w-2/3' : 'w-full'" />
      </div>
    </div>
    <div v-else-if="view.state === 'loading'" aria-busy="true" />
    <EmptyState
      v-else-if="view.state === 'missing'"
      :title="i18n.t('links.details.notFound.title')"
      :description="i18n.t('links.details.notFound.description')"
    />
    <ErrorState
      v-else-if="view.state === 'error'"
      :title="i18n.t('links.details.loadFailed')"
      @retry="retry"
    />
    <article
      v-else
      class="flex max-w-3xl flex-col gap-6"
      :class="revealed && 'content-in'"
      data-slot="link-details"
    >
      <template v-for="post in [PostDisplay.available(view.link)]" :key="view.link.id">
        <PostCard v-if="post !== undefined" class="max-w-xl" data-slot="post">
          <PostByline
            :name="post.author.name"
            :handle="post.author.handle"
            :avatar="PostDisplay.avatar(post.author)"
            :verified="post.author.verified"
            :href="PostDisplay.profileUrl(post.author.handle)"
          >
            <template v-if="post.createdAt !== null" #meta>
              <span data-slot="post-day">{{ PostDisplay.day(post.createdAt, i18n) }}</span>
            </template>
          </PostByline>
          <p
            v-if="post.replyTo !== null"
            data-slot="post-reply-to"
            class="text-meta text-muted-foreground"
          >
            {{ i18n.t("links.post.replyingTo", { handle: post.replyTo }) }}
          </p>
          <PostText v-if="post.text !== ''" :text="post.text" :entities="post.entities" />
          <p v-if="post.long" data-slot="post-long" class="text-meta text-muted-foreground">
            {{ i18n.t("links.post.long") }}
          </p>
          <PostMedia :media="PostDisplay.media(post)" />
          <PostCard v-if="post.quoted !== null" nested data-slot="post-quoted">
            <PostByline
              size="quote"
              :name="post.quoted.author.name"
              :handle="post.quoted.author.handle"
              :avatar="PostDisplay.avatar(post.quoted.author)"
              :verified="post.quoted.author.verified"
              :href="post.quoted.url"
            >
              <template v-if="post.quoted.createdAt !== null" #meta>
                <span>{{ PostDisplay.day(post.quoted.createdAt, i18n) }}</span>
              </template>
            </PostByline>
            <PostText
              v-if="post.quoted.text !== ''"
              size="body"
              :text="post.quoted.text"
              :entities="post.quoted.entities"
            />
            <PostMedia compact :media="PostDisplay.media(post.quoted)" />
          </PostCard>
          <MetaLine
            v-if="post.createdAt !== null || PostDisplay.counts(post, i18n).length > 0"
            data-slot="post-facts"
          >
            <span v-if="post.createdAt !== null">{{
              PostDisplay.moment(post.createdAt, i18n)
            }}</span>
            <span v-for="fact in PostDisplay.counts(post, i18n)" :key="fact">{{ fact }}</span>
          </MetaLine>
        </PostCard>
        <PostCard
          v-else-if="PostDisplay.isUnavailable(view.link)"
          class="max-w-xl"
          data-slot="post-unavailable"
        >
          <EmptyState
            :title="i18n.t(PostDisplay.unavailableTitle)"
            :description="i18n.t(PostDisplay.unavailableDescription)"
          >
            <template #icon><MessageSquareOff aria-hidden="true" /></template>
          </EmptyState>
        </PostCard>
        <MediaHero
          v-else
          :src="LinkDisplay.image(view.link)"
          :url="view.link.url"
          :cover="view.link.cover"
          :embed="YoutubeEmbed.player(view.link.url)"
          :aspect="YoutubeEmbed.aspect(view.link.url)"
          :title="LinkDisplay.title(view.link, i18n)"
        />
      </template>

      <header :class="['flex flex-col gap-3', view.link.post !== undefined && 'max-w-xl']">
        <Badge variant="outline" data-slot="link-kind">{{ kind(view.link) }}</Badge>
        <h1
          :class="view.link.post === undefined ? 'line-clamp-3 text-title break-words' : 'sr-only'"
        >
          {{ LinkDisplay.title(view.link, i18n) }}
        </h1>
        <div class="flex flex-wrap items-center justify-between gap-x-6 gap-y-4">
          <MetaLine>
            <a
              :href="view.link.url"
              target="_blank"
              rel="noopener noreferrer"
              data-slot="link-host"
              class="hover:text-foreground"
              >{{ LinkDisplay.domain(view.link) }}</a
            >
            <span
              v-if="view.link.author !== null && PostDisplay.available(view.link) === undefined"
              data-slot="link-author"
              data-shrink=""
              >{{ view.link.author }}</span
            >
            <span data-slot="link-saved">{{
              LinkDisplay.saved(view.link.createdAt, view.now, i18n)
            }}</span>
            <span v-if="deviceName(view.link) !== undefined" data-slot="link-device">{{
              deviceName(view.link)
            }}</span>
          </MetaLine>
          <div class="flex flex-wrap items-center gap-2 max-sm:w-full">
            <CopyButton
              v-if="PostDisplay.available(view.link)?.text"
              :label="i18n.t('links.copy.thing.postText')"
              :text="i18n.t('links.copy.text')"
              :value="PostDisplay.available(view.link)?.text ?? ''"
              class="max-sm:flex-1"
            />
            <Button variant="primary" class="max-sm:flex-1 sm:min-w-[96px]" as-child>
              <a
                ref="openAnchor"
                :href="view.link.post?.url ?? view.link.url"
                target="_blank"
                rel="noopener noreferrer"
                data-action="open"
                @click="open(view.link)"
              >
                {{
                  i18n.t(
                    view.link.post === undefined ? "links.details.open" : "links.details.openOnX",
                  )
                }}
                <ExternalLink aria-hidden="true" />
              </a>
            </Button>
          </div>
        </div>
      </header>

      <p v-if="summary(view.link)" data-slot="link-summary" class="max-w-[65ch] text-prose">
        {{ summary(view.link) }}
      </p>
      <p v-else-if="view.link.enrichedAt === null" class="text-meta text-muted-foreground">
        {{ i18n.t("links.summarizing") }}
      </p>

      <div
        v-if="view.link.tags.length > 0 || view.link.space != null"
        class="flex flex-wrap items-center gap-2"
      >
        <SpaceChip
          v-if="view.link.space != null"
          :as="RouterLink"
          :name="view.link.space.name"
          :color="view.link.space.color"
          v-bind="{
            to: {
              name: 'links',
              query: LinksAtoms.toQuery({
                ...LinksAtoms.defaultFilters,
                space: view.link.space.name,
              }),
            },
          }"
          data-filter="space"
        />
        <TagChip v-for="tag in view.link.tags" :key="tag" as-child>
          <RouterLink
            data-filter="tag"
            :to="{
              name: 'links',
              query: LinksAtoms.toQuery({ ...LinksAtoms.defaultFilters, tag }),
            }"
            >#{{ tag }}</RouterLink
          >
        </TagChip>
      </div>

      <LinkDetailsActions :link="view.link" @open="openFromKey" />

      <SimilarLinks :link="view.link" />

      <Disclosure :summary="i18n.t('links.details.details')">
        <dl class="grid grid-cols-[auto_minmax(0,1fr)] items-center gap-x-4 gap-y-1 text-meta">
          <dt class="text-muted-foreground">{{ i18n.t("links.details.saved") }}</dt>
          <dd>{{ formatDate(view.link.createdAt) }}</dd>
          <template v-if="view.link.language !== null">
            <dt class="text-muted-foreground">{{ i18n.t("links.details.language") }}</dt>
            <dd>{{ view.link.language }}</dd>
          </template>
          <dt class="text-muted-foreground">{{ i18n.t("links.details.url") }}</dt>
          <dd class="flex min-w-0 items-center gap-2" data-slot="link-url">
            <span class="truncate">{{ view.link.url }}</span>
            <CopyButton :label="i18n.t('links.copy.thing.url')" :value="view.link.url" />
          </dd>
          <template
            v-if="view.link.canonicalUrl !== null && view.link.canonicalUrl !== view.link.url"
          >
            <dt class="text-muted-foreground">{{ i18n.t("links.details.canonicalUrl") }}</dt>
            <dd class="flex min-w-0 items-center gap-2" data-slot="link-canonical-url">
              <span class="truncate">{{ view.link.canonicalUrl }}</span>
              <CopyButton
                :label="i18n.t('links.copy.thing.canonicalUrl')"
                :value="view.link.canonicalUrl"
              />
            </dd>
          </template>
        </dl>
      </Disclosure>

      <div class="flex flex-wrap items-center gap-3">
        <LinkDeleteButton
          v-model:failed="deleteFailed"
          :link="view.link"
          variant="destructive"
          :after-remove="leave"
        />
        <span v-if="deleteFailed" role="alert" class="text-meta text-destructive">
          {{ i18n.t("links.failed") }}
        </span>
      </div>
    </article>
    <Toaster :toasts="toasts" @dismiss="dismiss" @action="undo" />
  </section>
</template>

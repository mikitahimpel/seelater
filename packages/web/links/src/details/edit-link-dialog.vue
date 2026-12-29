<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import * as AtomVue from "@effect/atom-vue";
import type * as Link from "@seelater/contracts-domain/link";
import Button from "@seelater/web-ui/button";
import Dialog from "@seelater/web-ui/dialog";
import DialogClose from "@seelater/web-ui/dialog-close";
import DialogContent from "@seelater/web-ui/dialog-content";
import DialogDescription from "@seelater/web-ui/dialog-description";
import DialogFooter from "@seelater/web-ui/dialog-footer";
import DialogHeader from "@seelater/web-ui/dialog-header";
import DialogTitle from "@seelater/web-ui/dialog-title";
import Input from "@seelater/web-ui/input";
import * as Exit from "effect/Exit";
import { computed, ref, watch } from "vue";
import * as LinksAtoms from "../links-atoms.ts";
import * as EditLinkInput from "./edit-link-input.ts";

const i18n = useI18n();

const props = defineProps<{ open: boolean; link: Link.Link }>();
const emit = defineEmits<{ close: [] }>();

const title = ref("");
const tags = ref("");
const busy = ref(false);
const failed = ref(false);

watch(
  () => props.open,
  (open) => {
    if (!open) return;
    title.value = props.link.title ?? "";
    tags.value = EditLinkInput.tagsText(props.link);
    failed.value = false;
  },
  { immediate: true },
);

const edited = computed(() => EditLinkInput.parse(title.value, tags.value));
const invalid = computed(() => edited.value.rejected.length > 0);
const unchanged = computed(() => !EditLinkInput.changed(props.link, edited.value));

const save = AtomVue.useAtomSet(() => LinksAtoms.editLink, { mode: "promiseExit" });

const submit = async () => {
  if (busy.value || invalid.value || unchanged.value) return;
  busy.value = true;
  failed.value = false;
  const exit = await save({
    id: props.link.id,
    ...(edited.value.title === undefined ? {} : { title: edited.value.title }),
    tags: edited.value.tags,
  });
  busy.value = false;
  if (Exit.isSuccess(exit)) emit("close");
  else failed.value = true;
};
</script>

<template>
  <Dialog :open="open" @update:open="(next) => next || emit('close')">
    <DialogContent>
      <form class="flex flex-col gap-4" data-slot="edit-link" @submit.prevent="submit">
        <DialogHeader>
          <DialogTitle>{{ i18n.t("links.menu.edit") }}</DialogTitle>
          <DialogDescription>{{ i18n.t("links.edit.description") }}</DialogDescription>
        </DialogHeader>
        <label class="flex flex-col gap-2">
          <span class="text-label">{{ i18n.t("links.edit.title") }}</span>
          <Input
            :model-value="title"
            v-bind="{ 'data-field': 'title', autocomplete: 'off' }"
            @update:model-value="title = String($event ?? '')"
          />
        </label>
        <label class="flex flex-col gap-2">
          <span class="text-label">{{ i18n.t("links.edit.tags") }}</span>
          <Input
            :model-value="tags"
            v-bind="{
              'data-field': 'tags',
              autocomplete: 'off',
              placeholder: i18n.t('links.edit.tagsPlaceholder'),
            }"
            @update:model-value="tags = String($event ?? '')"
          />
        </label>
        <p v-if="invalid" role="alert" class="text-meta text-destructive" data-slot="edit-invalid">
          {{ i18n.t("links.edit.invalid", { tags: edited.rejected.join(", ") }) }}
        </p>
        <p v-else-if="failed" role="alert" class="text-meta text-destructive">
          {{ i18n.t("links.failed") }}
        </p>
        <DialogFooter>
          <DialogClose as-child>
            <Button data-action="cancel-edit">{{ i18n.t("links.cancel") }}</Button>
          </DialogClose>
          <Button as-child variant="primary">
            <button type="submit" data-action="save-edit" :disabled="busy || invalid || unchanged">
              {{ i18n.t("links.edit.save") }}
            </button>
          </Button>
        </DialogFooter>
      </form>
    </DialogContent>
  </Dialog>
</template>

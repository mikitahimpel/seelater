<script setup lang="ts">
import { useI18n } from "@seelater/web-i18n/i18n";
import * as AtomVue from "@effect/atom-vue";
import { Ellipsis, MonitorUp, Pencil, Share2 } from "@lucide/vue";
import * as Device from "@seelater/contracts-domain/device";
import Button from "@seelater/web-ui/button";
import DropdownMenu from "@seelater/web-ui/dropdown-menu";
import DropdownMenuContent from "@seelater/web-ui/dropdown-menu-content";
import DropdownMenuItem from "@seelater/web-ui/dropdown-menu-item";
import DropdownMenuLabel from "@seelater/web-ui/dropdown-menu-label";
import DropdownMenuSeparator from "@seelater/web-ui/dropdown-menu-separator";
import DropdownMenuTrigger from "@seelater/web-ui/dropdown-menu-trigger";
import Kbd from "@seelater/web-ui/kbd";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import { computed } from "vue";
import * as LinksAtoms from "../links-atoms.ts";

const i18n = useI18n();

defineProps<{ pending?: boolean }>();
const emit = defineEmits<{ edit: []; share: []; openOn: [device: Device.Device] }>();

const devices = AtomVue.useAtomValue(() => LinksAtoms.devices);
const targets = computed(() =>
  AsyncResult.isSuccess(devices.value)
    ? devices.value.value.filter(
        (device) => Device.isBrowserExtension(device.kind) && device.mode === "control",
      )
    : [],
);
</script>

<template>
  <DropdownMenu>
    <DropdownMenuTrigger as-child>
      <Button as-child variant="secondary" size="sm">
        <button
          type="button"
          data-action="more"
          :aria-label="i18n.t('links.menu.more')"
          :disabled="pending"
        >
          <Ellipsis aria-hidden="true" />
        </button>
      </Button>
    </DropdownMenuTrigger>
    <DropdownMenuContent align="end">
      <DropdownMenuItem data-action="edit" @select="emit('edit')">
        <Pencil aria-hidden="true" />
        {{ i18n.t("links.menu.edit") }}
        <Kbd class="ml-auto">E</Kbd>
      </DropdownMenuItem>
      <DropdownMenuItem data-action="share" @select="emit('share')">
        <Share2 aria-hidden="true" />
        {{ i18n.t("links.menu.share") }}
        <Kbd class="ml-auto">S</Kbd>
      </DropdownMenuItem>
      <template v-if="targets.length > 0">
        <DropdownMenuSeparator />
        <DropdownMenuLabel>{{ i18n.t("links.menu.openOn") }}</DropdownMenuLabel>
        <DropdownMenuItem
          v-for="device in targets"
          :key="device.id"
          data-action="open-on"
          @select="emit('openOn', device)"
        >
          <MonitorUp aria-hidden="true" />
          {{ device.name }}
        </DropdownMenuItem>
      </template>
    </DropdownMenuContent>
  </DropdownMenu>
</template>

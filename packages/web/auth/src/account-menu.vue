<script setup lang="ts">
import { useAtomSet, useAtomValue } from "@effect/atom-vue";
import { LogOut } from "@lucide/vue";
import AvatarButton from "@seelater/web-ui/avatar-button";
import DropdownMenu from "@seelater/web-ui/dropdown-menu";
import DropdownMenuContent from "@seelater/web-ui/dropdown-menu-content";
import DropdownMenuItem from "@seelater/web-ui/dropdown-menu-item";
import DropdownMenuLabel from "@seelater/web-ui/dropdown-menu-label";
import DropdownMenuSeparator from "@seelater/web-ui/dropdown-menu-separator";
import DropdownMenuTrigger from "@seelater/web-ui/dropdown-menu-trigger";
import { useI18n } from "@seelater/web-i18n/i18n";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import { computed, ref } from "vue";
import { useRouter } from "vue-router";
import * as AuthAtoms from "./auth-atoms.ts";
import * as Routes from "./routes.ts";

const props = defineProps<{
  alert?: string | undefined;
  heading?: string | undefined;
}>();
defineSlots<{ default?: () => unknown }>();

const router = useRouter();
const i18n = useI18n();

const me = useAtomValue(() => AuthAtoms.me);
const initial = computed(() => {
  if (!AsyncResult.isSuccess(me.value) || me.value.value.kind !== "user") return undefined;
  return props.heading?.charAt(0).toUpperCase() || undefined;
});

const name = computed(() =>
  props.alert
    ? i18n.t("auth.account.labelWithAlert", { alert: props.alert })
    : i18n.t("auth.account.label"),
);

const logout = useAtomSet(() => AuthAtoms.logout, { mode: "promiseExit" });
const pending = ref(false);

const signOut = async () => {
  pending.value = true;
  try {
    await logout(undefined);
    await router.push({ name: Routes.login });
  } finally {
    pending.value = false;
  }
};
</script>

<template>
  <DropdownMenu>
    <DropdownMenuTrigger as-child>
      <AvatarButton
        :initial="initial"
        :alert="alert !== undefined"
        v-bind="{ 'aria-label': name, title: name, 'data-test': 'account-menu' }"
      />
    </DropdownMenuTrigger>
    <DropdownMenuContent align="end" class="min-w-56">
      <template v-if="heading">
        <DropdownMenuLabel
          class="truncate"
          v-bind="{ 'data-test': 'account-name', title: heading }"
        >
          {{ heading }}
        </DropdownMenuLabel>
        <DropdownMenuSeparator />
      </template>
      <template v-if="$slots.default">
        <slot />
        <DropdownMenuSeparator />
      </template>
      <DropdownMenuItem :disabled="pending" data-test="sign-out" @select="signOut">
        <LogOut aria-hidden="true" />
        {{ i18n.t("auth.account.signOut") }}
      </DropdownMenuItem>
    </DropdownMenuContent>
  </DropdownMenu>
</template>

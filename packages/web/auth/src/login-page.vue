<script setup lang="ts">
import { useAtom, useAtomSet, useAtomValue } from "@effect/atom-vue";
import type * as Invite from "@seelater/contracts-domain/invite";
import type * as Catalogs from "@seelater/web-i18n/catalogs";
import { useI18n } from "@seelater/web-i18n/i18n";
import Button from "@seelater/web-ui/button";
import CenteredScreen from "@seelater/web-ui/centered-screen";
import SignInMark from "@seelater/web-ui/sign-in-mark";
import TextLink from "@seelater/web-ui/text-link";
import * as PageNavigation from "@seelater/web-platform/page-navigation";
import Wordmark from "@seelater/web-ui/wordmark";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import * as Atom from "effect/reactivity/Atom";
import { computed, ref, watch } from "vue";
import { useRoute, useRouter } from "vue-router";
import * as AuthAtoms from "./auth-atoms.ts";
import * as InviteAtoms from "./invite-atoms.ts";
import * as Routes from "./routes.ts";
import * as SignInAtoms from "./sign-in-atoms.ts";

const noInvite = Atom.make(AsyncResult.initial<InviteAtoms.InviteState>());

const props = defineProps<{
  invite?: Invite.InviteToken | null;
}>();

const inviteCheck = useAtomValue(() =>
  props.invite ? InviteAtoms.invite(props.invite) : noInvite,
);
const inviteState = computed(() => {
  if (props.invite === undefined) return undefined;
  if (props.invite === null) return "closed";
  if (AsyncResult.isSuccess(inviteCheck.value)) return inviteCheck.value.value.state;
  return AsyncResult.isFailure(inviteCheck.value) ? "unknown" : "checking";
});

const route = useRoute();
const i18n = useI18n();
const router = useRouter();
const setSignedOut = useAtomSet(() => AuthAtoms.signedOut);

const signedIn = ref(false);
const openApp = () => {
  signedIn.value = true;
  setSignedOut(false);
  const path = Routes.returnTo(route.query);
  if (Routes.isServerPath(path)) PageNavigation.navigateTo(path);
  else void router.push(path);
};

const providers = useAtomValue(() => SignInAtoms.providers);
const googleOn = computed(
  () => AsyncResult.isSuccess(providers.value) && providers.value.value.google,
);
const joining = computed(() => props.invite && inviteState.value === "open");
const [passkeyIn, runSignIn] = useAtom(() => SignInAtoms.signInWithPasskey);
const [passkeyUp, runSignUp] = useAtom(() => SignInAtoms.signUpWithPasskey);
const passkeyResult = ref<"in" | "up" | undefined>();
const passkeyOutcome = computed(() => {
  const result = passkeyResult.value === "up" ? passkeyUp.value : passkeyIn.value;
  return passkeyResult.value !== undefined && AsyncResult.isSuccess(result)
    ? result.value
    : undefined;
});
const passkeyBusy = computed(
  () =>
    (passkeyResult.value === "up" ? passkeyUp.value : passkeyIn.value).waiting &&
    passkeyResult.value !== undefined,
);
watch(passkeyOutcome, (outcome) => {
  if (outcome === "signedIn") openApp();
});
const passkey = (mode: "in" | "up") => {
  passkeyResult.value = mode;
  if (mode === "up" && props.invite) runSignUp(props.invite);
  else runSignIn();
};
const passkeyMessages: Partial<Record<SignInAtoms.PasskeyOutcome, Catalogs.MessageKey>> = {
  unknown: "auth.passkey.unknown",
  exists: "auth.passkey.exists",
  unsupported: "auth.passkey.unsupported",
  closed: "auth.passkey.closed",
  rateLimited: "auth.passkey.rateLimited",
  failed: "auth.passkey.failed",
};
const passkeyText = computed(() => {
  const outcome = passkeyOutcome.value;
  const message: Catalogs.MessageKey | undefined =
    outcome === undefined ? undefined : passkeyMessages[outcome];
  return message === undefined ? undefined : i18n.t(message);
});

const google = () =>
  PageNavigation.navigateTo(
    SignInAtoms.googleStartUrl({
      invite: joining.value ? (props.invite ?? undefined) : undefined,
      redirect: Routes.returnTo(route.query),
    }),
  );
const googleText = computed(() => {
  const message = SignInAtoms.googleErrorMessage(route.query[SignInAtoms.errorParam]);
  return message === undefined ? undefined : i18n.t(message);
});
</script>

<template>
  <CenteredScreen dark>
    <SignInMark />
    <Wordmark as="h1" size="xl"><span>SeeLater</span></Wordmark>

    <template v-if="!signedIn">
      <p
        v-if="inviteState !== undefined"
        class="max-w-sm text-center text-body"
        :class="inviteState === 'checking' || inviteState === 'unknown' ? 'invisible' : undefined"
        :role="inviteState === 'closed' ? 'alert' : undefined"
        data-test="invite"
        :data-state="inviteState"
      >
        {{
          i18n.t(inviteState === "closed" ? "auth.login.invite.closed" : "auth.login.invite.open")
        }}
      </p>
      <p
        v-if="googleText ?? passkeyText"
        role="alert"
        class="max-w-sm text-center text-body"
        data-test="sign-in-error"
      >
        {{ passkeyText ?? googleText }}
      </p>
      <div class="flex w-full max-w-xs flex-col gap-2">
        <Button as-child variant="primary" size="lg" class="w-full">
          <button
            type="button"
            :disabled="passkeyBusy"
            data-test="passkey"
            @click="passkey(joining ? 'up' : 'in')"
          >
            {{ i18n.t("auth.login.passkey") }}
          </button>
        </Button>
        <Button v-if="googleOn" as-child size="lg" class="w-full">
          <button type="button" data-test="google" @click="google">
            {{ i18n.t("auth.login.google") }}
          </button>
        </Button>
      </div>
      <p class="text-meta text-muted-foreground">
        <template v-if="joining">
          {{ i18n.t("auth.login.member") }}
          <TextLink as-child
            ><button type="button" data-test="passkey-sign-in" @click="passkey('in')">
              {{ i18n.t("auth.login.passkeySignIn") }}
            </button></TextLink
          >
        </template>
        <template v-else>{{ i18n.t("auth.login.methods") }}</template>
      </p>
    </template>

    <p v-else class="text-body text-muted-foreground" data-test="signed-in">
      {{ i18n.t("auth.login.signedIn") }}
    </p>
  </CenteredScreen>
</template>

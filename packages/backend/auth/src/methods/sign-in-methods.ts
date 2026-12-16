import * as GoogleConfig from "@seelater/backend-platform/google-config";
import * as UsersRepo from "@seelater/backend-users/users-repo";
import * as Security from "@seelater/contracts-api/security";
import * as Errors from "@seelater/contracts-domain/errors";
import * as SignIn from "@seelater/contracts-domain/sign-in";
import * as Effect from "effect/Effect";
import * as PasskeysRepo from "../passkeys/passkeys-repo.ts";

export const accountId = (provider: SignIn.AccountProvider, subject: string): SignIn.AccountId =>
  SignIn.AccountId.make(`${provider}:${subject}`);

const parseAccountId = (id: SignIn.AccountId) => {
  const at = id.indexOf(":");
  const provider = id.slice(0, at);
  const subject = id.slice(at + 1);
  return at > 0 && provider === "google" && subject !== ""
    ? { provider: provider as SignIn.AccountProvider, subject }
    : undefined;
};

export const providers = Effect.gen(function* () {
  const google = yield* GoogleConfig.GoogleConfig;
  return { google: google.configured } satisfies SignIn.SignInProviders;
});

export const list = Effect.gen(function* () {
  const current = yield* Security.CurrentUser;
  const users = yield* UsersRepo.UsersRepo;
  const passkeys = yield* PasskeysRepo.PasskeysRepo;
  const identities = yield* users.listIdentities(current.id).pipe(Effect.orDie);
  const accounts: Array<SignIn.LinkedAccount> = identities.map((identity) => ({
    id: accountId(identity.provider, identity.subject),
    provider: identity.provider,
    label: identity.label === null || identity.label === "" ? null : identity.label,
    linkedAt: identity.createdAt,
  }));
  return {
    passkeys: (yield* passkeys.list.pipe(Effect.orDie)).map(PasskeysRepo.toPasskey),
    accounts,
    providers: yield* providers,
  } satisfies SignIn.SignInMethods;
}).pipe(Effect.withSpan("listSignInMethods"));

const lastMethod = () =>
  new Errors.Conflict({ message: "This is your last way to sign in. Add another one first." });

export const removePasskey = Effect.fn("removePasskey")(function* (id: SignIn.PasskeyId) {
  const methods = yield* list;
  if (!methods.passkeys.some((passkey) => passkey.id === id)) {
    return yield* new Errors.NotFound({ resource: "passkey", id });
  }
  if (SignIn.count(methods) <= 1) return yield* lastMethod();
  const passkeys = yield* PasskeysRepo.PasskeysRepo;
  if (!(yield* passkeys.remove(id).pipe(Effect.orDie))) {
    return yield* new Errors.NotFound({ resource: "passkey", id });
  }
});

export const removeAccount = Effect.fn("removeAccount")(function* (id: SignIn.AccountId) {
  const current = yield* Security.CurrentUser;
  const methods = yield* list;
  const account = methods.accounts.find((candidate) => candidate.id === id);
  const parsed = parseAccountId(id);
  if (account === undefined || parsed === undefined) {
    return yield* new Errors.NotFound({ resource: "account", id });
  }
  if (SignIn.count(methods) <= 1) return yield* lastMethod();
  const users = yield* UsersRepo.UsersRepo;
  if (
    !(yield* users.unlinkIdentity(current.id, parsed.provider, parsed.subject).pipe(Effect.orDie))
  ) {
    return yield* new Errors.NotFound({ resource: "account", id });
  }
});

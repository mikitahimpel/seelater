import * as GoogleConfig from "@seelater/backend-platform/google-config";
import * as SeeLaterConfig from "@seelater/backend-platform/seelater-config";
import * as AcceptInvite from "@seelater/backend-users/accept-invite";
import * as SecretHash from "@seelater/backend-users/secret-hash";
import * as UsersRepo from "@seelater/backend-users/users-repo";
import type * as Security from "@seelater/contracts-api/security";
import * as SignInGroup from "@seelater/contracts-api/sign-in";
import * as Invite from "@seelater/contracts-domain/invite";
import type * as User from "@seelater/contracts-domain/user";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as Option from "effect/Option";
import * as Redacted from "effect/Redacted";
import * as Result from "effect/Result";
import * as ReturnPath from "../sign-in/return-path.ts";
import * as StartSession from "../sessions/start-session.ts";
import * as AppHandoffsStore from "./app-handoffs-store.ts";
import * as GoogleClient from "./google-client.ts";
import * as GoogleFlowsStore from "./google-flows-store.ts";
import * as Pkce from "./pkce.ts";

export const bindingCookieName = "stash_google";

export const redirectUri = (webOrigin: string) => `${webOrigin}/api/auth/google/callback`;

export const scope = "openid email";

const random = Pkce.randomSecret;

export interface StartOptions {
  readonly redirect?: string | undefined;
  readonly invite?: Invite.InviteToken | undefined;
  readonly linkUserId?: User.UserId | undefined;
  readonly appChallenge?: string | undefined;
}

export const start = Effect.fn("googleStart")(function* (options: StartOptions) {
  const config = yield* GoogleConfig.GoogleConfig;
  const seeLater = yield* SeeLaterConfig.SeeLaterConfig;
  const store = yield* GoogleFlowsStore.GoogleFlowsStore;
  if (!config.configured) return yield* Effect.die("Google sign-in is not configured");

  const state = random();
  const verifier = random();
  const nonce = random();
  const binding = random();
  const fallback = options.linkUserId === undefined ? "/" : "/settings#security";
  const redirect = ReturnPath.sanitize(options.redirect);
  yield* store.put(state, {
    verifier,
    nonce,
    bindingHash: yield* SecretHash.hash(binding),
    redirect: redirect === "/" ? fallback : redirect,
    ...(options.invite === undefined ? {} : { invite: options.invite }),
    ...(options.linkUserId === undefined ? {} : { linkUserId: options.linkUserId }),
    ...(options.appChallenge === undefined ? {} : { appChallenge: options.appChallenge }),
  });
  const url = new URL(config.endpoints.authorization);
  url.search = new URLSearchParams({
    response_type: "code",
    client_id: config.clientId,
    redirect_uri: redirectUri(seeLater.webOrigin),
    scope,
    state,
    nonce,
    code_challenge: yield* Pkce.challengeOf(verifier),
    code_challenge_method: "S256",
    prompt: "select_account",
  }).toString();
  return { location: url.toString(), binding: Redacted.make(binding) };
});

export interface Outcome {
  readonly location: string;
  readonly session?: Effect.Success<ReturnType<typeof StartSession.startSession>>;
}

export const appLocation = (name: string, value: string) =>
  `${SignInGroup.appCallbackUrl}?${new URLSearchParams({ [name]: value })}`;

const withError = (page: string, code: SignInGroup.GoogleCallbackError) =>
  page === SignInGroup.appCallbackUrl
    ? appLocation(SignInGroup.callbackErrorParam, code)
    : ReturnPath.withParam(page, SignInGroup.callbackErrorParam, code);

const pageFor = (flow: GoogleFlowsStore.StoredGoogleFlow | undefined) => {
  if (flow?.appChallenge !== undefined) return SignInGroup.appCallbackUrl;
  if (flow?.linkUserId !== undefined) return "/settings";
  if (flow?.invite !== undefined) return `${Invite.invitePath}${flow.invite}`;
  if (flow !== undefined && flow.redirect !== "/") {
    return ReturnPath.withParam("/login", "redirect", flow.redirect);
  }
  return "/login";
};

const isOwnerEmail = (email: string | null, ownerEmail: string | undefined) =>
  email !== null && ownerEmail !== undefined && email.toLowerCase() === ownerEmail.toLowerCase();

const claimOwner = (account: GoogleClient.GoogleAccount) =>
  Effect.gen(function* () {
    const seeLater = yield* SeeLaterConfig.SeeLaterConfig;
    if (!isOwnerEmail(account.email, seeLater.ownerEmail)) return false;
    const users = yield* UsersRepo.UsersRepo;
    const identity = {
      provider: "google" as const,
      subject: account.sub,
      label: account.email ?? "",
    };
    const claimed = yield* users.claimOwner(identity, yield* DateTime.now);
    if (claimed) yield* Effect.log("owner: claimed by the OWNER_EMAIL Google account");
    return claimed;
  });

const resolveUser = (account: GoogleClient.GoogleAccount, invite: Invite.InviteToken | undefined) =>
  Effect.gen(function* () {
    const users = yield* UsersRepo.UsersRepo;
    const known = yield* users.findByIdentity("google", account.sub);
    if (Option.isSome(known)) {
      return Option.some<Security.CurrentUser["Service"]>({
        id: known.value.id,
        role: known.value.role,
      });
    }
    if (yield* claimOwner(account)) {
      return Option.some<Security.CurrentUser["Service"]>({ id: UsersRepo.ownerId, role: "owner" });
    }
    if (invite === undefined) return Option.none();
    const created = yield* AcceptInvite.acceptInvite(invite, {
      provider: "google",
      subject: account.sub,
      label: account.email ?? "",
    });
    if (Option.isSome(created)) yield* Effect.log(`members: ${created.value.id} joined by invite`);
    return Option.map(created, (user) => ({ id: user.id, role: user.role }));
  });

const handOffToApp = (userId: User.UserId, codeChallenge: string) =>
  Effect.gen(function* () {
    const handoffs = yield* AppHandoffsStore.AppHandoffsStore;
    const code = random();
    yield* handoffs.put({ codeHash: yield* SecretHash.hash(code), userId, codeChallenge });
    return code;
  });

export const callback = Effect.fn("googleCallback")(function* (
  query: SignInGroup.GoogleCallback,
  binding: string | undefined,
) {
  const seeLater = yield* SeeLaterConfig.SeeLaterConfig;
  const store = yield* GoogleFlowsStore.GoogleFlowsStore;
  const google = yield* GoogleClient.GoogleClient;
  const users = yield* UsersRepo.UsersRepo;

  const stored = query.state === undefined ? Option.none() : yield* store.take(query.state);
  if (Option.isNone(stored)) return { location: withError("/login", "google_expired") };
  const flow = stored.value;
  const failed = (code: SignInGroup.GoogleCallbackError): Outcome => ({
    location: withError(pageFor(flow), code),
  });
  if (binding === undefined || (yield* SecretHash.hash(binding)) !== flow.bindingHash) {
    return failed("google_expired");
  }
  if (query.error !== undefined || query.code === undefined) return failed("google_denied");

  const account = yield* google
    .exchangeCode({
      code: query.code,
      verifier: Redacted.make(flow.verifier),
      redirectUri: redirectUri(seeLater.webOrigin),
    })
    .pipe(
      Effect.flatMap((idToken) => google.verifyIdToken(idToken, flow.nonce)),
      Effect.tapError((error) => Effect.logWarning(`google sign-in: ${error.reason}`)),
      Effect.result,
    );
  if (Result.isFailure(account)) return failed("google_failed");

  if (flow.linkUserId !== undefined) {
    const identity = {
      provider: "google" as const,
      subject: account.success.sub,
      label: account.success.email ?? "",
    };
    const linked = yield* users
      .linkIdentity(flow.linkUserId, identity, yield* DateTime.now)
      .pipe(Effect.orDie);
    if (!linked) {
      const owner = yield* users.findByIdentity("google", identity.subject).pipe(Effect.orDie);
      const mine = Option.isSome(owner) && owner.value.id === flow.linkUserId;
      if (!mine) return failed("google_taken");
    }
    return { location: flow.redirect } satisfies Outcome;
  }

  const user = yield* resolveUser(account.success, flow.invite).pipe(Effect.orDie);
  if (Option.isNone(user)) return failed("google_not_allowed");
  if (flow.appChallenge !== undefined) {
    const code = yield* handOffToApp(user.value.id, flow.appChallenge);
    return { location: appLocation(SignInGroup.appCodeParam, code) } satisfies Outcome;
  }
  const session = yield* StartSession.startSession(user.value.id, { method: "google" }).pipe(
    Effect.orDie,
  );
  return { location: flow.redirect, session } satisfies Outcome;
});

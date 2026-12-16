import * as AcceptInvite from "@seelater/backend-users/accept-invite";
import * as SecretHash from "@seelater/backend-users/secret-hash";
import * as UsersRepo from "@seelater/backend-users/users-repo";
import * as Security from "@seelater/contracts-api/security";
import * as Errors from "@seelater/contracts-domain/errors";
import type * as Invite from "@seelater/contracts-domain/invite";
import * as SignIn from "@seelater/contracts-domain/sign-in";
import * as User from "@seelater/contracts-domain/user";
import {
  generateAuthenticationOptions,
  generateRegistrationOptions,
  type AuthenticationResponseJSON,
  type RegistrationResponseJSON,
  verifyAuthenticationResponse,
  verifyRegistrationResponse,
} from "@simplewebauthn/server";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as Base64Url from "effect/encoding/Base64Url";
import * as Option from "effect/Option";
import * as Result from "effect/Result";
import * as PasskeyChallenges from "./passkey-challenges.ts";
import * as PasskeysRepo from "./passkeys-repo.ts";
import * as RelyingParty from "./relying-party.ts";

export const algorithms = [-7, -257];

export const timeout = 120_000;

const notAllowed = (message = "That passkey doesn't open an account here") =>
  new Errors.LoginNotAllowed({ message });

const attempt = <A>(run: () => Promise<A>) =>
  Effect.tryPromise({ try: run, catch: () => "invalid" as const });

const userHandle = (id: User.UserId) => new TextEncoder().encode(id) as Uint8Array<ArrayBuffer>;

const transportsOf = (credential: SignIn.PasskeyCredential): string | null => {
  const transports = credential.response["transports"];
  return Array.isArray(transports) && transports.every((value) => typeof value === "string")
    ? JSON.stringify(transports)
    : null;
};

const parseTransports = (value: string | null): Array<string> | undefined => {
  if (value === null) return undefined;
  try {
    const parsed: unknown = JSON.parse(value);
    return Array.isArray(parsed)
      ? parsed.filter((t): t is string => typeof t === "string")
      : undefined;
  } catch {
    return undefined;
  }
};

const asJson = (options: object): SignIn.PasskeyOptions =>
  JSON.parse(JSON.stringify(options)) as SignIn.PasskeyOptions;

const defaultName = (synced: boolean) => (synced ? "Synced passkey" : "Passkey");

const verifyRegistration = (credential: SignIn.PasskeyCredential, challenge: string) =>
  Effect.gen(function* () {
    const rp = yield* RelyingParty.relyingParty;
    const verified = yield* attempt(() =>
      verifyRegistrationResponse({
        response: credential as unknown as RegistrationResponseJSON,
        expectedChallenge: challenge,
        expectedOrigin: rp.origin,
        expectedRPID: rp.id,
        requireUserVerification: true,
        supportedAlgorithmIDs: algorithms,
      }),
    ).pipe(Effect.result);
    if (Result.isFailure(verified) || !verified.success.verified) return Option.none();
    const info = verified.success.registrationInfo;
    const id = SignIn.PasskeyId.make(info.credential.id);
    return Option.some({
      id,
      publicKey: Base64Url.encode(info.credential.publicKey),
      counter: info.credential.counter,
      transports: transportsOf(credential),
      synced: info.credentialBackedUp && info.credentialDeviceType === "multiDevice",
    });
  });

const registrationOptions = (user: {
  readonly id: User.UserId;
  readonly name: string;
  readonly exclude?: ReadonlyArray<PasskeysRepo.StoredPasskey>;
}) =>
  Effect.gen(function* () {
    const rp = yield* RelyingParty.relyingParty;
    return yield* Effect.promise(() =>
      generateRegistrationOptions({
        rpName: rp.name,
        rpID: rp.id,
        userID: userHandle(user.id),
        userName: user.name,
        userDisplayName: user.name,
        timeout,
        attestationType: "none",
        excludeCredentials: (user.exclude ?? []).map((passkey) => ({
          id: passkey.id,
          ...(parseTransports(passkey.transports) === undefined
            ? {}
            : { transports: parseTransports(passkey.transports)! }),
        })),
        authenticatorSelection: { residentKey: "required", userVerification: "required" },
        supportedAlgorithmIDs: algorithms,
      }),
    );
  });

export const signInOptions = Effect.fn("passkeySignInOptions")(function* () {
  const rp = yield* RelyingParty.relyingParty;
  const challenges = yield* PasskeyChallenges.PasskeyChallenges;
  const options = yield* Effect.promise(() =>
    generateAuthenticationOptions({ rpID: rp.id, timeout, userVerification: "required" }),
  );
  const challengeId = yield* challenges.put({ kind: "sign-in", challenge: options.challenge });
  return { challengeId, options: asJson(options) };
});

export const signIn = Effect.fn("passkeySignIn")(function* (
  challengeId: SignIn.ChallengeId,
  credential: SignIn.PasskeyCredential,
) {
  const rp = yield* RelyingParty.relyingParty;
  const challenges = yield* PasskeyChallenges.PasskeyChallenges;
  const repo = yield* PasskeysRepo.PasskeysRepo;
  const users = yield* UsersRepo.UsersRepo;

  const challenge = yield* challenges.take(challengeId);
  if (Option.isNone(challenge) || challenge.value.kind !== "sign-in") {
    return yield* notAllowed("The sign-in took too long. Try again.");
  }
  const stored = yield* repo.find(credential.id).pipe(Effect.orDie);
  if (Option.isNone(stored)) return yield* notAllowed();
  const passkey = stored.value;
  const publicKey = Base64Url.decode(passkey.publicKey);
  if (Result.isFailure(publicKey)) return yield* Effect.die("stored public key is not base64url");
  const transports = parseTransports(passkey.transports);
  const verified = yield* attempt(() =>
    verifyAuthenticationResponse({
      response: credential as unknown as AuthenticationResponseJSON,
      expectedChallenge: challenge.value.challenge,
      expectedOrigin: rp.origin,
      expectedRPID: rp.id,
      credential: {
        id: passkey.id,
        publicKey: publicKey.success as Uint8Array<ArrayBuffer>,
        counter: passkey.counter,
        ...(transports === undefined ? {} : { transports: transports as never }),
      },
      requireUserVerification: true,
    }),
  ).pipe(Effect.result);
  if (Result.isFailure(verified) || !verified.success.verified) return yield* notAllowed();

  yield* repo
    .touch(passkey, verified.success.authenticationInfo.newCounter, yield* DateTime.now)
    .pipe(Effect.orDie);
  const user = yield* users.findById(passkey.userId).pipe(Effect.orDie);
  if (Option.isNone(user)) return yield* notAllowed();
  return { id: user.value.id, role: user.value.role } satisfies Security.CurrentUser["Service"];
});

export const signUpOptions = Effect.fn("passkeySignUpOptions")(function* (
  invite: Invite.InviteToken,
) {
  const challenges = yield* PasskeyChallenges.PasskeyChallenges;
  const open = yield* AcceptInvite.findOpenInvite(invite).pipe(Effect.orDie);
  if (Option.isNone(open)) return yield* new Errors.NotFound({ resource: "invite", id: "" });
  const userId = User.UserId.make(crypto.randomUUID());
  const options = yield* registrationOptions({ id: userId, name: "SeeLater" });
  const challengeId = yield* challenges.put({
    kind: "sign-up",
    challenge: options.challenge,
    userId,
    inviteHash: yield* SecretHash.hash(invite),
  });
  return { challengeId, options: asJson(options) };
});

export const signUp = Effect.fn("passkeySignUp")(function* (
  challengeId: SignIn.ChallengeId,
  invite: Invite.InviteToken,
  credential: SignIn.PasskeyCredential,
  displayName: string | undefined,
) {
  const challenges = yield* PasskeyChallenges.PasskeyChallenges;
  const repo = yield* PasskeysRepo.PasskeysRepo;
  const challenge = yield* challenges.take(challengeId);
  if (
    Option.isNone(challenge) ||
    challenge.value.kind !== "sign-up" ||
    challenge.value.inviteHash !== (yield* SecretHash.hash(invite))
  ) {
    return yield* notAllowed("The sign-up took too long. Try again.");
  }
  const { userId } = challenge.value;
  const made = yield* verifyRegistration(credential, challenge.value.challenge);
  if (Option.isNone(made)) return yield* notAllowed("The passkey could not be checked.");
  if (Option.isSome(yield* repo.find(made.value.id).pipe(Effect.orDie))) {
    return yield* notAllowed("That passkey already opens an account. Sign in with it.");
  }
  const now = yield* DateTime.now;
  const user = yield* AcceptInvite.acceptInvite(invite, {
    id: userId,
    displayName: displayName ?? "",
    also: (id) => [
      PasskeysRepo.insertStatement({
        ...made.value,
        userId: id,
        name: defaultName(made.value.synced),
        createdAt: now,
      }),
    ],
  }).pipe(Effect.orDie);
  if (Option.isNone(user)) return yield* new Errors.NotFound({ resource: "invite", id: "" });
  yield* Effect.log(`members: ${user.value.id} joined by invite with a passkey`);
  return { id: user.value.id, role: user.value.role } satisfies Security.CurrentUser["Service"];
});

export const addOptions = Effect.fn("passkeyAddOptions")(function* () {
  const current = yield* Security.CurrentUser;
  const challenges = yield* PasskeyChallenges.PasskeyChallenges;
  const repo = yield* PasskeysRepo.PasskeysRepo;
  const users = yield* UsersRepo.UsersRepo;
  const user = yield* users.findById(current.id).pipe(Effect.orDie);
  const name = Option.match(user, { onNone: () => "SeeLater", onSome: (u) => u.displayName });
  const options = yield* registrationOptions({
    id: current.id,
    name,
    exclude: yield* repo.list.pipe(Effect.orDie),
  });
  const challengeId = yield* challenges.put({
    kind: "add",
    challenge: options.challenge,
    userId: current.id,
  });
  return { challengeId, options: asJson(options) };
});

export const add = Effect.fn("passkeyAdd")(function* (
  challengeId: SignIn.ChallengeId,
  credential: SignIn.PasskeyCredential,
  name: string | undefined,
) {
  const current = yield* Security.CurrentUser;
  const challenges = yield* PasskeyChallenges.PasskeyChallenges;
  const repo = yield* PasskeysRepo.PasskeysRepo;
  const challenge = yield* challenges.take(challengeId);
  if (
    Option.isNone(challenge) ||
    challenge.value.kind !== "add" ||
    challenge.value.userId !== current.id
  ) {
    return yield* new Errors.ValidationError({ message: "The passkey took too long. Try again." });
  }
  const made = yield* verifyRegistration(credential, challenge.value.challenge);
  if (Option.isNone(made)) {
    return yield* new Errors.ValidationError({ message: "The passkey could not be checked." });
  }
  const createdAt = yield* DateTime.now;
  const passkey = { ...made.value, name: name ?? defaultName(made.value.synced), createdAt };
  if (!(yield* repo.insert(passkey).pipe(Effect.orDie))) {
    return yield* new Errors.Conflict({ message: "This passkey is already added" });
  }
  return PasskeysRepo.toPasskey({ ...passkey, userId: current.id, lastUsedAt: null });
});

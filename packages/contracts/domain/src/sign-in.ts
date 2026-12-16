import { Schema } from "effect";
import * as Timestamp from "./timestamp.ts";

export const SignInMethod = Schema.Literals(["passkey", "google"]).annotate({
  identifier: "SignInMethod",
});
export type SignInMethod = typeof SignInMethod.Type;

export const AccountProvider = Schema.Literals(["google"]).annotate({
  identifier: "AccountProvider",
});
export type AccountProvider = typeof AccountProvider.Type;

export const PasskeyId = Schema.String.pipe(
  Schema.check(
    Schema.isPattern(/^[A-Za-z0-9_-]{16,1366}$/, {
      message: "Expected a base64url credential id",
    }),
  ),
  Schema.brand("PasskeyId"),
).annotate({ identifier: "PasskeyId" });
export type PasskeyId = typeof PasskeyId.Type;

export const PasskeyName = Schema.String.pipe(
  Schema.check(Schema.isNonEmpty(), Schema.isMaxLength(64)),
).annotate({ identifier: "PasskeyName" });

export const Passkey = Schema.Struct({
  id: PasskeyId,
  name: PasskeyName,
  createdAt: Timestamp.Timestamp,
  lastUsedAt: Schema.NullOr(Timestamp.Timestamp),
  synced: Schema.Boolean,
}).annotate({ identifier: "Passkey" });
export type Passkey = typeof Passkey.Type;

export const AccountId = Schema.String.pipe(
  Schema.check(Schema.isNonEmpty(), Schema.isMaxLength(300)),
  Schema.brand("AccountId"),
).annotate({ identifier: "AccountId" });
export type AccountId = typeof AccountId.Type;

export const LinkedAccount = Schema.Struct({
  id: AccountId,
  provider: AccountProvider,
  label: Schema.NullOr(Schema.String),
  linkedAt: Timestamp.Timestamp,
}).annotate({ identifier: "LinkedAccount" });
export type LinkedAccount = typeof LinkedAccount.Type;

export const SignInProviders = Schema.Struct({
  google: Schema.Boolean,
}).annotate({ identifier: "SignInProviders" });
export type SignInProviders = typeof SignInProviders.Type;

export const SignInMethods = Schema.Struct({
  passkeys: Schema.Array(Passkey),
  accounts: Schema.Array(LinkedAccount),
  providers: SignInProviders,
}).annotate({ identifier: "SignInMethods" });
export type SignInMethods = typeof SignInMethods.Type;

export const count = (methods: Pick<SignInMethods, "passkeys" | "accounts">): number =>
  methods.passkeys.length + methods.accounts.length;

export const PasskeyOptions = Schema.JsonObject.annotate({ identifier: "PasskeyOptions" });
export type PasskeyOptions = typeof PasskeyOptions.Type;

export const ChallengeId = Schema.String.pipe(
  Schema.check(Schema.isPattern(/^[A-Za-z0-9_-]{16,64}$/)),
  Schema.brand("ChallengeId"),
).annotate({ identifier: "ChallengeId" });
export type ChallengeId = typeof ChallengeId.Type;

export const PasskeyChallenge = Schema.Struct({
  challengeId: ChallengeId,
  options: PasskeyOptions,
}).annotate({ identifier: "PasskeyChallenge" });
export type PasskeyChallenge = typeof PasskeyChallenge.Type;

export const PasskeyCredential = Schema.Struct({
  id: Schema.String.pipe(Schema.check(Schema.isNonEmpty(), Schema.isMaxLength(1366))),
  rawId: Schema.String.pipe(Schema.check(Schema.isNonEmpty(), Schema.isMaxLength(1366))),
  type: Schema.Literal("public-key"),
  response: Schema.JsonObject,
  clientExtensionResults: Schema.JsonObject,
  authenticatorAttachment: Schema.optionalKey(Schema.String),
}).annotate({ identifier: "PasskeyCredential" });
export type PasskeyCredential = typeof PasskeyCredential.Type;

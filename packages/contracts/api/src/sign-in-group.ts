import * as ApiToken from "@seelater/contracts-domain/api-token";
import * as Device from "@seelater/contracts-domain/device";
import * as Invite from "@seelater/contracts-domain/invite";
import * as SignIn from "@seelater/contracts-domain/sign-in";
import { Schema } from "effect";
import { HttpApiEndpoint, HttpApiGroup, HttpApiSchema } from "effect/http-api";
import * as ErrorStatuses from "./error-statuses.ts";
import * as Security from "./security.ts";

export const SignedIn = Schema.Struct({ me: Security.UserPrincipal }).annotate({
  identifier: "SignedIn",
});
export type SignedIn = typeof SignedIn.Type;

export const PasskeySignIn = Schema.Struct({
  challengeId: SignIn.ChallengeId,
  credential: SignIn.PasskeyCredential,
}).annotate({ identifier: "PasskeySignIn" });
export type PasskeySignIn = typeof PasskeySignIn.Type;

export const PasskeySignUpOptions = Schema.Struct({ invite: Invite.InviteToken }).annotate({
  identifier: "PasskeySignUpOptions",
});
export type PasskeySignUpOptions = typeof PasskeySignUpOptions.Type;

export const PasskeySignUp = Schema.Struct({
  challengeId: SignIn.ChallengeId,
  invite: Invite.InviteToken,
  credential: SignIn.PasskeyCredential,
  displayName: Schema.optionalKey(Schema.String.pipe(Schema.check(Schema.isMaxLength(100)))),
}).annotate({ identifier: "PasskeySignUp" });
export type PasskeySignUp = typeof PasskeySignUp.Type;

export const AddPasskey = Schema.Struct({
  challengeId: SignIn.ChallengeId,
  credential: SignIn.PasskeyCredential,
  name: Schema.optionalKey(SignIn.PasskeyName),
}).annotate({ identifier: "AddPasskey" });
export type AddPasskey = typeof AddPasskey.Type;

export const ReturnPath = Schema.String.pipe(Schema.check(Schema.isMaxLength(2048))).annotate({
  identifier: "ReturnPath",
});

export const GoogleApp = Schema.Literals(["ios"]).annotate({ identifier: "GoogleApp" });
export type GoogleApp = typeof GoogleApp.Type;

const pkceString = Schema.String.pipe(Schema.check(Schema.isPattern(/^[A-Za-z0-9._~-]{43,128}$/)));

export const AppCodeChallenge = pkceString.annotate({ identifier: "AppCodeChallenge" });

export const AppCodeVerifier = pkceString.annotate({ identifier: "AppCodeVerifier" });

export const AppHandoffCode = Schema.String.pipe(
  Schema.check(Schema.isPattern(/^[A-Za-z0-9_-]{20,100}$/)),
).annotate({ identifier: "AppHandoffCode" });

export const GoogleStart = Schema.Struct({
  invite: Schema.optionalKey(Invite.InviteToken),
  redirect: Schema.optionalKey(ReturnPath),
  app: Schema.optionalKey(GoogleApp),
  codeChallenge: Schema.optionalKey(AppCodeChallenge),
}).annotate({ identifier: "GoogleStart" });
export type GoogleStart = typeof GoogleStart.Type;

export const GoogleCallback = Schema.Struct({
  code: Schema.optionalKey(Schema.String),
  state: Schema.optionalKey(Schema.String),
  error: Schema.optionalKey(Schema.String),
}).annotate({ identifier: "GoogleCallback" });
export type GoogleCallback = typeof GoogleCallback.Type;

export const GoogleLink = Schema.Struct({ redirect: Schema.optionalKey(ReturnPath) }).annotate({
  identifier: "GoogleLink",
});
export type GoogleLink = typeof GoogleLink.Type;

export const GoogleLinkStarted = Schema.Struct({ url: Schema.String }).annotate({
  identifier: "GoogleLinkStarted",
});
export type GoogleLinkStarted = typeof GoogleLinkStarted.Type;

export const GoogleCallbackError = Schema.Literals([
  "google_denied",
  "google_expired",
  "google_not_allowed",
  "google_taken",
  "google_failed",
]).annotate({ identifier: "GoogleCallbackError" });
export type GoogleCallbackError = typeof GoogleCallbackError.Type;

export const callbackErrorParam = "signin";

export const appCallbackUrl = "seelater://auth/google";

export const appCodeParam = "code";

export const appHandoffTtlSeconds = 120;

export const GoogleExchange = Schema.Struct({
  code: AppHandoffCode,
  codeVerifier: AppCodeVerifier,
  deviceName: Device.DeviceName,
}).annotate({ identifier: "GoogleExchange" });
export type GoogleExchange = typeof GoogleExchange.Type;

export class SignInGroup extends HttpApiGroup.make("signIn")
  .add(
    HttpApiEndpoint.get("providers", "/auth/providers", {
      success: SignIn.SignInProviders,
    }),
    HttpApiEndpoint.post("passkeyOptions", "/auth/passkey/options", {
      success: SignIn.PasskeyChallenge,
      error: ErrorStatuses.RateLimited,
    }),
    HttpApiEndpoint.post("passkeySignIn", "/auth/passkey/sign-in", {
      payload: PasskeySignIn,
      success: SignedIn,
      error: [ErrorStatuses.LoginNotAllowed, ErrorStatuses.RateLimited],
    }),
    HttpApiEndpoint.post("passkeySignUpOptions", "/auth/passkey/sign-up/options", {
      payload: PasskeySignUpOptions,
      success: SignIn.PasskeyChallenge,
      error: [ErrorStatuses.NotFound, ErrorStatuses.RateLimited],
    }),
    HttpApiEndpoint.post("passkeySignUp", "/auth/passkey/sign-up", {
      payload: PasskeySignUp,
      success: SignedIn,
      error: [ErrorStatuses.NotFound, ErrorStatuses.LoginNotAllowed, ErrorStatuses.RateLimited],
    }),
    HttpApiEndpoint.get("googleStart", "/auth/google/start", {
      query: GoogleStart,
      success: HttpApiSchema.Empty(302),
      error: ErrorStatuses.RateLimited,
    }),
    HttpApiEndpoint.get("googleCallback", "/auth/google/callback", {
      query: GoogleCallback,
      success: HttpApiSchema.Empty(302),
    }),
    HttpApiEndpoint.post("googleExchange", "/auth/google/exchange", {
      payload: GoogleExchange,
      success: ApiToken.CreatedApiToken.pipe(HttpApiSchema.status(201)),
      error: [ErrorStatuses.NotFound, ErrorStatuses.RateLimited],
    }),
  )
  .add(
    HttpApiEndpoint.get("methods", "/auth/methods", {
      success: SignIn.SignInMethods,
      error: ErrorStatuses.Forbidden,
    }).middleware(Security.Authorization),
    HttpApiEndpoint.post("passkeyAddOptions", "/auth/passkeys/options", {
      success: SignIn.PasskeyChallenge,
      error: ErrorStatuses.Forbidden,
    }).middleware(Security.Authorization),
    HttpApiEndpoint.post("passkeyAdd", "/auth/passkeys", {
      payload: AddPasskey,
      success: SignIn.Passkey.pipe(HttpApiSchema.status(201)),
      error: [ErrorStatuses.Forbidden, ErrorStatuses.ValidationError, ErrorStatuses.Conflict],
    }).middleware(Security.Authorization),
    HttpApiEndpoint.delete("passkeyRemove", "/auth/passkeys/:id", {
      params: { id: SignIn.PasskeyId },
      success: HttpApiSchema.NoContent,
      error: [ErrorStatuses.Forbidden, ErrorStatuses.NotFound, ErrorStatuses.Conflict],
    }).middleware(Security.Authorization),
    HttpApiEndpoint.post("googleLink", "/auth/google/link", {
      payload: GoogleLink,
      success: GoogleLinkStarted,
      error: ErrorStatuses.Forbidden,
    }).middleware(Security.Authorization),
    HttpApiEndpoint.delete("accountRemove", "/auth/accounts/:id", {
      params: { id: SignIn.AccountId },
      success: HttpApiSchema.NoContent,
      error: [ErrorStatuses.Forbidden, ErrorStatuses.NotFound, ErrorStatuses.Conflict],
    }).middleware(Security.Authorization),
  ) {}

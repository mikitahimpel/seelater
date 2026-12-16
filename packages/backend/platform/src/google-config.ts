import * as Context from "effect/Context";
import * as Data from "effect/Data";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Redacted from "effect/Redacted";
import * as Schema from "effect/Schema";

export interface Endpoints {
  readonly issuer: string;
  readonly authorization: string;
  readonly token: string;
  readonly jwks: string;
}

export const googleEndpoints: Endpoints = {
  issuer: "https://accounts.google.com",
  authorization: "https://accounts.google.com/o/oauth2/v2/auth",
  token: "https://oauth2.googleapis.com/token",
  jwks: "https://www.googleapis.com/oauth2/v3/certs",
};

export const googleIssuerAliases: ReadonlyArray<string> = ["accounts.google.com"];

export const fakeEndpoints = (origin: string): Endpoints => ({
  issuer: origin,
  authorization: `${origin}/authorize`,
  token: `${origin}/token`,
  jwks: `${origin}/jwks`,
});

export type Config =
  | { readonly configured: false }
  | {
      readonly configured: true;
      readonly clientId: string;
      readonly clientSecret: Redacted.Redacted<string>;
      readonly endpoints: Endpoints;
    };

export class GoogleConfig extends Context.Service<GoogleConfig, Config>()(
  "@seelater/backend-platform/GoogleConfig",
) {}

export class GoogleConfigError extends Data.TaggedError("GoogleConfigError")<{
  readonly cause: unknown;
}> {}

const Optional = Schema.optional(Schema.String);

export const Env = Schema.Struct({
  GOOGLE_CLIENT_ID: Optional,
  GOOGLE_CLIENT_SECRET: Optional,
  GOOGLE_FAKE_IDP: Optional,
});
export type Env = typeof Env.Encoded;

const present = (value: string | undefined): value is string =>
  value !== undefined && value.trim() !== "";

export const fromEnv = (env: unknown): Effect.Effect<Config, GoogleConfigError> =>
  Schema.decodeUnknownEffect(Env)(env).pipe(
    Effect.map((vars): Config => {
      if (!present(vars.GOOGLE_CLIENT_ID) || !present(vars.GOOGLE_CLIENT_SECRET)) {
        return { configured: false };
      }
      return {
        configured: true,
        clientId: vars.GOOGLE_CLIENT_ID,
        clientSecret: Redacted.make(vars.GOOGLE_CLIENT_SECRET),
        endpoints: present(vars.GOOGLE_FAKE_IDP)
          ? fakeEndpoints(new URL(vars.GOOGLE_FAKE_IDP).origin)
          : googleEndpoints,
      };
    }),
    Effect.mapError((cause) => new GoogleConfigError({ cause })),
  );

export const layerFromEnv = (env: unknown): Layer.Layer<GoogleConfig, GoogleConfigError> =>
  Layer.effect(GoogleConfig)(fromEnv(env));

export const isConfigured = (env: Partial<Env>): boolean =>
  present(env.GOOGLE_CLIENT_ID) && present(env.GOOGLE_CLIENT_SECRET);

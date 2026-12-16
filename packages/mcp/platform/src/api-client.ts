import * as ApiToken from "@stash/contracts-domain/api-token";
import * as Api from "@stash/contracts-api/api";
import * as InternalApi from "@stash/contracts-api/internal-api";
import * as Security from "@stash/contracts-api/security";
import { Context, Effect, Layer, Option, Redacted } from "effect";
import { FetchHttpClient, HttpClientRequest } from "effect/http";
import { HttpApiClient, HttpApiMiddleware } from "effect/http-api";

export interface ApiEnv {
  readonly API: Fetcher;
}

export const baseUrl = "https://api.internal";

export class StashApiClient extends Context.Service<
  StashApiClient,
  HttpApiClient.ForApi<typeof Api.StashApi>
>()("@stash/mcp-platform/StashApiClient") {}

export class GrantApiToken extends Context.Service<GrantApiToken, Redacted.Redacted<string>>()(
  "@stash/mcp-platform/GrantApiToken",
) {}

export const layerHttpClient = (binding: Fetcher) =>
  FetchHttpClient.layer.pipe(
    Layer.provide(
      Layer.succeed(FetchHttpClient.Fetch)(((input, init) =>
        binding.fetch(input, init)) as typeof globalThis.fetch),
    ),
  );

export const layerAuthorization = (fallback: Option.Option<Redacted.Redacted<string>>) =>
  HttpApiMiddleware.layerClient(Security.Authorization, ({ next, request }) =>
    Effect.flatMap(Effect.serviceOption(GrantApiToken), (grant) =>
      Option.match(
        Option.orElse(grant, () => fallback),
        {
          onNone: () => next(request),
          onSome: (token) => next(HttpClientRequest.bearerToken(request, Redacted.value(token))),
        },
      ),
    ),
  );

export interface Options {
  readonly token?: Redacted.Redacted<string>;
}

export const layer = (env: ApiEnv, options: Options = {}): Layer.Layer<StashApiClient> =>
  Layer.effect(StashApiClient)(HttpApiClient.make(Api.StashApi, { baseUrl })).pipe(
    Layer.provide([
      layerHttpClient(env.API),
      layerAuthorization(Option.fromNullishOr(options.token)),
    ]),
  );

export const createMcpTokenForSession = (env: ApiEnv, session: Redacted.Redacted<string>) =>
  HttpApiClient.make(InternalApi.InternalApi, { baseUrl }).pipe(
    Effect.flatMap((client) =>
      client.internal.createMcpTokenForSession({
        payload: { session: Redacted.value(session) },
      }),
    ),
    Effect.map((created) => ({ id: created.id, token: created.token, userId: created.userId })),
    Effect.provide(layerHttpClient(env.API)),
  );

export const revokeOwnToken = (
  env: ApiEnv,
  token: Redacted.Redacted<string>,
  id: ApiToken.ApiTokenId,
) =>
  Effect.gen(function* () {
    const client = yield* StashApiClient;
    yield* client.tokens.revoke({ params: { id } });
  }).pipe(Effect.provide(layer(env, { token })));

export const isTokenActive = (env: ApiEnv, token: Redacted.Redacted<string>) =>
  Effect.gen(function* () {
    const client = yield* StashApiClient;
    return yield* client.auth.me().pipe(
      Effect.as(true),
      Effect.catchTag("Unauthorized", () => Effect.succeed(false)),
      Effect.catch(() => Effect.succeed(true)),
    );
  }).pipe(Effect.provide(layer(env, { token })));

import { OAuthProvider, type OAuthHelpers } from "@cloudflare/workers-oauth-provider";
import * as OAuthHandler from "./oauth-handler.ts";

export interface Bindings {
  readonly OAUTH_KV: KVNamespace;
  readonly MCP_ORIGIN: string;
  readonly MCP_LEGACY_ORIGINS?: string;
  readonly WEB_ORIGIN?: string;
}

export type ProviderEnv = Bindings & { readonly OAUTH_PROVIDER: OAuthHelpers };

export interface Options {
  readonly env: Pick<Bindings, "MCP_ORIGIN" | "MCP_LEGACY_ORIGINS" | "WEB_ORIGIN">;
  readonly mcpPath: string;
  readonly mcp: (request: Request, apiToken: string) => Promise<Response>;
  readonly mintForSession: NonNullable<OAuthHandler.Options["webSignIn"]>["mintForSession"];
  readonly isApiTokenActive: (apiToken: string) => Promise<boolean>;
}

export const sharesWebOrigin = (
  origin: string,
  env: { readonly WEB_ORIGIN?: string | undefined },
) =>
  env.WEB_ORIGIN !== undefined &&
  env.WEB_ORIGIN !== "" &&
  new URL(env.WEB_ORIGIN).origin === origin;

export const make = (options: Options) => {
  const currentOrigin = new URL(options.env.MCP_ORIGIN).origin;
  const current = makeFor(currentOrigin, options);
  const legacyOrigins = parseOrigins(options.env.MCP_LEGACY_ORIGINS).filter(
    (origin) => origin !== currentOrigin,
  );
  if (legacyOrigins.length === 0) return current;
  const legacy = new Map(legacyOrigins.map((origin) => [origin, makeFor(origin, options)]));
  return {
    fetch: (request: Request, env: ProviderEnv, ctx: ExecutionContext) => {
      const provider = legacy.get(new URL(request.url).origin) ?? current;
      return provider.fetch(request as never, env, ctx);
    },
  };
};

const parseOrigins = (list: string | undefined): ReadonlyArray<string> => {
  const entries = (list ?? "").split(",").map((entry) => entry.trim());
  const origins = entries.filter((entry) => entry !== "").map((entry) => new URL(entry).origin);
  return [...new Set(origins)];
};

const makeFor = (origin: string, options: Options) => {
  const { mcp, mcpPath, isApiTokenActive, mintForSession } = options;
  const handleOAuth = OAuthHandler.make({
    origin,
    ...(sharesWebOrigin(origin, options.env) ? { webSignIn: { mintForSession } } : {}),
  });

  const reauthorize = () =>
    new Response(null, {
      status: 401,
      headers: {
        "cache-control": "no-store",
        "www-authenticate": `Bearer realm="OAuth", resource_metadata="${origin}/.well-known/oauth-protected-resource${mcpPath}", error="invalid_token", error_description="The SeeLater token was revoked. Sign in again."`,
      },
    });

  const serveMcp = async (request: Request, env: ProviderEnv, ctx: ExecutionContext) => {
    const { props, auth } = ctx as ExecutionContext & {
      readonly props?: Partial<OAuthHandler.Props>;
      readonly auth?: { readonly token?: string };
    };
    const apiToken = props?.apiToken;
    if (apiToken !== undefined && (await isApiTokenActive(apiToken))) {
      return mcp(request, apiToken);
    }
    const token =
      auth?.token === undefined ? null : await env.OAUTH_PROVIDER.unwrapToken(auth.token);
    if (token !== null) await env.OAUTH_PROVIDER.revokeGrant(token.grantId, token.userId);
    return reauthorize();
  };

  return new OAuthProvider<ProviderEnv>({
    apiRoute: mcpPath,
    apiHandler: {
      fetch: (request, env, ctx) => serveMcp(request as unknown as Request, env, ctx) as never,
    },
    defaultHandler: {
      fetch: (request, env) =>
        handleOAuth(request as unknown as Request, env.OAUTH_PROVIDER) as never,
    },
    authorizeEndpoint: OAuthHandler.authorizePath,
    tokenEndpoint: "/token",
    clientRegistrationEndpoint: "/register",
    resourceMetadata: {
      resource: `${origin}${mcpPath}`,
      authorization_servers: [origin],
      bearer_methods_supported: ["header"],
      resource_name: "SeeLater",
    },
  });
};

import * as OAuthHandler from "./oauth-handler.ts";
import * as OAuthProvider from "./oauth-provider.ts";

export const handleLoginNotConfigured = (
  request: Request,
  env: { readonly MCP_ORIGIN: string; readonly WEB_ORIGIN?: string | undefined },
): Response | undefined => {
  const url = new URL(request.url);
  const { pathname } = url;
  const isSignInPage =
    pathname === OAuthHandler.authorizePath ||
    pathname.startsWith(`${OAuthHandler.authorizePath}/`);
  if (!isSignInPage) return undefined;
  if (OAuthProvider.sharesWebOrigin(url.origin, env)) return undefined;
  const current = new URL(env.MCP_ORIGIN).origin;
  const message = OAuthProvider.sharesWebOrigin(current, env)
    ? `Sign in on SeeLater's own address: add the connector again with ${current}/mcp.\n`
    : "Signing in from Claude needs the site's own domain, which this deployment has not.\n";
  return new Response(message, {
    status: 503,
    headers: { "content-type": "text/plain; charset=utf-8" },
  });
};

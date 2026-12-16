export interface Fetcher {
  readonly fetch: (request: Request) => Promise<Response>;
}

export interface WorkerEnv {
  readonly API: Fetcher;
  readonly MCP?: Fetcher;
  readonly STASH_WEB_ORIGIN?: string;
  readonly STASH_FORMER_HOSTS?: string;
  readonly APPLE_TEAM_ID?: string;
  readonly APPLE_BUNDLE_ID?: string;
  readonly ASSETS: Fetcher;
}

const apiPrefix = "/api";

const apiPath = (pathname: string): string | undefined => {
  if (pathname === apiPrefix) return "/";
  return pathname.startsWith(`${apiPrefix}/`) ? pathname.slice(apiPrefix.length) : undefined;
};

const mcpPaths = ["/mcp", "/authorize", "/token", "/register"];
const mcpMetadataPrefix = "/.well-known/oauth-";

const isMcpPath = (pathname: string): boolean =>
  pathname.startsWith(mcpMetadataPrefix) ||
  mcpPaths.some((path) => pathname === path || pathname.startsWith(`${path}/`));

const appleAssociationPath = "/.well-known/apple-app-site-association";

const defaultAppleBundleId = "link.seelater.ios";

const appleTeamIdPattern = /^[A-Z0-9]{10}$/;
const bundleIdPattern = /^[A-Za-z0-9.-]+$/;

const appleAssociationMaxAgeSeconds = 3600;

const appleAssociation = (env: WorkerEnv): string | undefined => {
  const teamId = env.APPLE_TEAM_ID?.trim() ?? "";
  const bundleId = env.APPLE_BUNDLE_ID?.trim() || defaultAppleBundleId;
  if (!appleTeamIdPattern.test(teamId) || !bundleIdPattern.test(bundleId)) return undefined;
  return JSON.stringify({ webcredentials: { apps: [`${teamId}.${bundleId}`] } });
};

const appleAssociationResponse = (request: Request, env: WorkerEnv): Response => {
  const body = appleAssociation(env);
  if (body === undefined) return new Response("Not found", { status: 404 });
  const headers = {
    "content-type": "application/json",
    "cache-control": `public, max-age=${appleAssociationMaxAgeSeconds}`,
  };
  return new Response(request.method === "HEAD" ? null : body, { status: 200, headers });
};

const isRead = (request: Request): boolean => request.method === "GET" || request.method === "HEAD";

const siteOrigin = (env: WorkerEnv): URL | undefined => {
  try {
    return env.STASH_WEB_ORIGIN === undefined ? undefined : new URL(env.STASH_WEB_ORIGIN);
  } catch {
    return undefined;
  }
};

const formerHosts = (env: WorkerEnv): ReadonlyArray<string> =>
  (env.STASH_FORMER_HOSTS ?? "")
    .split(",")
    .map((name) => name.trim().toLowerCase())
    .filter((name) => name !== "");

const isFormerDomain = (url: URL, env: WorkerEnv): boolean =>
  formerHosts(env).includes(url.hostname);

const isOldHost = (url: URL, site: URL, env: WorkerEnv): boolean => {
  if (url.hostname === site.hostname) return false;
  return url.hostname.endsWith(".workers.dev") || isFormerDomain(url, env);
};

export default {
  fetch(request: Request, env: WorkerEnv): Promise<Response> {
    const url = new URL(request.url);
    const path = apiPath(url.pathname);
    if (path !== undefined) {
      url.pathname = path;
      return env.API.fetch(new Request(url, request));
    }
    if (url.pathname === appleAssociationPath && isRead(request)) {
      return Promise.resolve(appleAssociationResponse(request, env));
    }
    const site = siteOrigin(env);
    if (env.MCP !== undefined && isFormerDomain(url, env) && isMcpPath(url.pathname)) {
      return env.MCP.fetch(request);
    }
    if (site !== undefined && isOldHost(url, site, env)) {
      if (!isRead(request)) return env.ASSETS.fetch(request);
      const target = new URL(`${url.pathname}${url.search}`, site);
      return Promise.resolve(
        new Response(null, { status: 301, headers: { location: target.href } }),
      );
    }
    if (env.MCP !== undefined && site?.host === url.host && isMcpPath(url.pathname)) {
      return env.MCP.fetch(request);
    }
    return env.ASSETS.fetch(request);
  },
};

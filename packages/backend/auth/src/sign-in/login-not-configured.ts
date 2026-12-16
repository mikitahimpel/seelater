import * as GoogleConfig from "@seelater/backend-platform/google-config";

const googlePaths = new Set([
  "GET /auth/google/start",
  "GET /auth/google/callback",
  "POST /auth/google/exchange",
  "POST /auth/google/link",
]);

export interface Env extends Partial<GoogleConfig.Env> {
  readonly WEB_ORIGIN: string;
}

const notConfigured = (env: Env, provider: string) =>
  Response.json(
    { _tag: "NotConfigured", message: `${provider} login is not configured on this deployment` },
    {
      status: 503,
      headers: {
        "access-control-allow-origin": env.WEB_ORIGIN,
        "access-control-allow-credentials": "true",
        vary: "Origin",
      },
    },
  );

export const handleLoginNotConfigured = (request: Request, env: Env): Response | undefined => {
  const route = `${request.method} ${new URL(request.url).pathname}`;
  if (googlePaths.has(route) && !GoogleConfig.isConfigured(env)) {
    return notConfigured(env, "Google");
  }
  return undefined;
};

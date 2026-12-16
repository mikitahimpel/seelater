import { handleLoginNotConfigured } from "@seelater/mcp-auth/login-not-configured";
import * as OAuthProvider from "@seelater/mcp-auth/oauth-provider";
import * as ApiClient from "@seelater/mcp-platform/api-client";
import { env } from "cloudflare:workers";
import { Context, Effect, Layer, Redacted, Scheduler } from "effect";
import { HttpRouter } from "effect/http";
import * as McpServer from "./mcp-server.ts";
import type { WorkerEnv } from "./worker-env.ts";

const workerEnv = env as unknown as WorkerEnv;

const syncScheduler = Layer.succeed(Scheduler.Scheduler)(new Scheduler.MixedScheduler("sync"));
const mcp = HttpRouter.toWebHandler(
  McpServer.layer(ApiClient.layer(workerEnv)).pipe(Layer.provideMerge(syncScheduler)),
);

const provider = OAuthProvider.make({
  env: workerEnv,
  mcpPath: McpServer.path,
  mcp: (request, apiToken) =>
    mcp.handler(request, Context.make(ApiClient.GrantApiToken, Redacted.make(apiToken))),
  mintForSession: (session) =>
    Effect.runPromise(
      ApiClient.createMcpTokenForSession(workerEnv, Redacted.make(session)).pipe(
        Effect.map(({ id, token, userId }) => ({
          token: Redacted.value(token),
          userId,
          revoke: () =>
            Effect.runPromise(ApiClient.revokeOwnToken(workerEnv, token, id).pipe(Effect.ignore)),
        })),
        Effect.catchTag("Unauthorized", () => Effect.succeed(null)),
      ),
    ),
  isApiTokenActive: (apiToken) =>
    Effect.runPromise(ApiClient.isTokenActive(workerEnv, Redacted.make(apiToken))),
});

export default {
  fetch: (request, env, ctx) =>
    handleLoginNotConfigured(request, workerEnv) ?? provider.fetch(request, env, ctx),
} satisfies ExportedHandler<OAuthProvider.ProviderEnv>;

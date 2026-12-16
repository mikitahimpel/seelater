import type * as OAuthProvider from "@stash/mcp-auth/oauth-provider";
import type * as ApiClient from "@stash/mcp-platform/api-client";

export interface WorkerEnv extends ApiClient.ApiEnv, OAuthProvider.Bindings {}

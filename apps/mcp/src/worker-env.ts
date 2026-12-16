import type * as OAuthProvider from "@seelater/mcp-auth/oauth-provider";
import type * as ApiClient from "@seelater/mcp-platform/api-client";

export interface WorkerEnv extends ApiClient.ApiEnv, OAuthProvider.Bindings {}

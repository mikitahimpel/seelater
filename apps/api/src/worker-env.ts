import type * as AnthropicConfig from "@stash/backend-platform/anthropic-config";
import type * as GoogleConfig from "@stash/backend-platform/google-config";
import type * as Live from "@stash/backend-platform/live";
import type * as StashConfig from "@stash/backend-platform/stash-config";

export interface WorkerEnv
  extends
    StashConfig.Env,
    Partial<GoogleConfig.Env>,
    Partial<AnthropicConfig.Env>,
    Pick<Live.PlatformEnv, "DB" | "ENRICHMENT_QUEUE" | "KV">,
    Partial<Pick<Live.PlatformEnv, "VECTORS" | "AI" | "BLOBS" | "LINK_EVENTS">> {
  readonly VECTORS_USER_PROPERTY?: string;
  readonly SMOKE_ROUTES: string;
}

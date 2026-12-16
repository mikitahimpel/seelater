import type * as AnthropicConfig from "@seelater/backend-platform/anthropic-config";
import type * as GoogleConfig from "@seelater/backend-platform/google-config";
import type * as Live from "@seelater/backend-platform/live";
import type * as SeeLaterConfig from "@seelater/backend-platform/seelater-config";

export interface WorkerEnv
  extends
    SeeLaterConfig.Env,
    Partial<GoogleConfig.Env>,
    Partial<AnthropicConfig.Env>,
    Pick<Live.PlatformEnv, "DB" | "ENRICHMENT_QUEUE" | "KV">,
    Partial<Pick<Live.PlatformEnv, "VECTORS" | "AI" | "BLOBS" | "LINK_EVENTS">> {
  readonly VECTORS_USER_PROPERTY?: string;
  readonly SMOKE_ROUTES: string;
}

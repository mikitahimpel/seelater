import * as ApiClient from "@stash/mcp-platform/api-client";
import * as DigestToolkit from "@stash/mcp-tools-digest/digest-toolkit";
import * as LinksTools from "@stash/mcp-tools-links/links-tools";
import * as TabsToolkit from "@stash/mcp-tools-tabs/tabs-toolkit";
import { Layer } from "effect";
import { McpProtocol, McpServer, Toolkit } from "effect/ai";

export const path = "/mcp";

const protocols = [
  McpProtocol.v2026_07_28,
  McpProtocol.v2025_11_25,
  McpProtocol.v2025_06_18,
  McpProtocol.v2025_03_26,
] as const;

const tools = Layer.mergeAll(
  LinksTools.layer,
  McpServer.toolkit(Toolkit.merge(TabsToolkit.toolkit, DigestToolkit.toolkit)).pipe(
    Layer.provide([TabsToolkit.layer, DigestToolkit.layer]),
  ),
);

export const layer = (api: Layer.Layer<ApiClient.StashApiClient>) =>
  tools.pipe(
    Layer.provideMerge(McpServer.layerHttp({ name: "stash", version: "0.0.0", path, protocols })),
    Layer.provide(api),
    Layer.orDie,
  );

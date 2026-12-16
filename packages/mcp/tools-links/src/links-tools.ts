import * as ApiClient from "@seelater/mcp-platform/api-client";
import { Effect, Layer } from "effect";
import { McpSchema, McpServer, Toolkit } from "effect/ai";
import * as GetLinkTool from "./get-link-tool.ts";
import * as ListLinksTool from "./list-links-tool.ts";
import * as ListSpacesTool from "./list-spaces-tool.ts";
import * as SaveLinkTool from "./save-link-tool.ts";
import * as SearchLinksTool from "./search-links-tool.ts";
import * as SetLinkStatusTool from "./set-link-status-tool.ts";

export const toolkit = Toolkit.make(
  SaveLinkTool.tool,
  SearchLinksTool.tool,
  ListLinksTool.tool,
  ListSpacesTool.tool,
  GetLinkTool.tool,
  SetLinkStatusTool.tool,
);

const handlers = toolkit.toLayer(
  Effect.gen(function* () {
    const api = yield* ApiClient.SeeLaterApiClient;
    return toolkit.of({
      save_link: SaveLinkTool.handle(api),
      search_links: SearchLinksTool.handle(api),
      list_links: ListLinksTool.handle(api),
      list_spaces: ListSpacesTool.handle(api),
      get_link: GetLinkTool.handle(api),
      set_link_status: SetLinkStatusTool.handle(api),
    });
  }),
);

const texts: Record<string, (structured: any) => string> = {
  [SaveLinkTool.tool.name]: SaveLinkTool.text,
  [SearchLinksTool.tool.name]: SearchLinksTool.text,
  [ListLinksTool.tool.name]: ListLinksTool.text,
  [ListSpacesTool.tool.name]: ListSpacesTool.text,
  [GetLinkTool.tool.name]: GetLinkTool.text,
  [SetLinkStatusTool.tool.name]: SetLinkStatusTool.text,
};

const withText = (
  name: string,
  result: McpSchema.CallToolResult | McpSchema.InputRequired,
): McpSchema.CallToolResult | McpSchema.InputRequired => {
  const text = texts[name];
  return result instanceof McpSchema.CallToolResult &&
    result.isError !== true &&
    result.structuredContent !== undefined &&
    text !== undefined
    ? new McpSchema.CallToolResult({
        ...result,
        content: [{ type: "text", text: text(result.structuredContent) }],
      })
    : result;
};

export const layer: Layer.Layer<never, never, ApiClient.SeeLaterApiClient> = Layer.effectDiscard(
  Effect.gen(function* () {
    const server = yield* McpServer.McpServer;
    yield* McpServer.registerToolkit(toolkit).pipe(
      Effect.provideService(
        McpServer.McpServer,
        McpServer.McpServer.of({
          ...server,
          addTool: (options) =>
            server.addTool({
              ...options,
              handle: (payload) =>
                Effect.map(options.handle(payload), (result) =>
                  withText(options.tool.name, result),
                ),
            }),
        }),
      ),
    );
  }),
).pipe(Layer.provide(handlers), Layer.provide(McpServer.McpServer.layer));

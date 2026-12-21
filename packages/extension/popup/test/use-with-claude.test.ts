import { describe, expect, it } from "@effect/vitest";
import * as Storage from "@seelater/ext-platform/browser-storage";
import * as Testing from "@seelater/ext-platform/testing";
import * as Effect from "effect/Effect";
import * as Option from "effect/Option";
import * as UseWithClaude from "../src/use-with-claude.ts";
import * as PopupApi from "./popup-api.ts";

const connector = "https://seelater.example.com/mcp";

const handler = PopupApi.make({ connect: { mcpUrl: connector } }).handler;

describe("use with Claude", () => {
  it.effect("offers the connector address from the api", () =>
    Effect.gen(function* () {
      expect(yield* UseWithClaude.address).toBe(connector);
    }).pipe(Effect.provide(Testing.make({ config: PopupApi.config, handler }))),
  );

  it.effect("has no address when the server has none", () =>
    Effect.gen(function* () {
      expect(yield* UseWithClaude.address).toBeNull();
    }).pipe(
      Effect.provide(
        Testing.make({
          config: PopupApi.config,
          handler: PopupApi.make({ connect: { mcpUrl: null } }).handler,
        }),
      ),
    ),
  );

  it.effect("copies the address, remembers it, and stops offering it", () =>
    Effect.gen(function* () {
      expect(yield* UseWithClaude.copy(connector)).toBe(true);
      expect(yield* (yield* Testing.TestClipboard).written).toEqual([connector]);
      const stored = yield* (yield* Storage.Storage).get(UseWithClaude.copiedKey);
      expect(Option.getOrNull(stored)).toBe(true);
      expect(yield* UseWithClaude.address).toBeNull();
    }).pipe(Effect.provide(Testing.make({ config: PopupApi.config, handler }))),
  );
});

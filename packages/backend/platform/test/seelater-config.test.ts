import { describe, expect, it } from "@effect/vitest";
import * as Effect from "effect/Effect";
import * as SeeLaterConfig from "../src/seelater-config.ts";
import * as Testing from "../src/testing.ts";

const env = { WEB_ORIGIN: "https://example.com" };

describe("SeeLaterConfig", () => {
  it.effect("reads vars from env, with a default archive age", () =>
    Effect.gen(function* () {
      expect(yield* SeeLaterConfig.fromEnv(env)).toEqual({
        webOrigin: "https://example.com",
        archiveAfterDays: 30,
      });
      const custom = yield* SeeLaterConfig.fromEnv({ ...env, ARCHIVE_AFTER_DAYS: "7" });
      expect(custom.archiveAfterDays).toBe(7);
    }),
  );

  it.effect("reads the owner's e-mail address, and none when it is blank", () =>
    Effect.gen(function* () {
      const withOwner = yield* SeeLaterConfig.fromEnv({
        ...env,
        OWNER_EMAIL: " owner@example.com ",
      });
      expect(withOwner.ownerEmail).toBe("owner@example.com");
      const blank = yield* SeeLaterConfig.fromEnv({ ...env, OWNER_EMAIL: "" });
      expect(blank.ownerEmail).toBeUndefined();
    }),
  );

  it.effect("rejects missing or invalid vars", () =>
    Effect.gen(function* () {
      for (const bad of [
        {},
        { ...env, WEB_ORIGIN: "" },
        { ...env, WEB_ORIGIN: "https://example.com/app" },
        { ...env, WEB_ORIGIN: "not a url" },
        { ...env, ARCHIVE_AFTER_DAYS: "0" },
        { ...env, ARCHIVE_AFTER_DAYS: "1.5" },
      ]) {
        const error = yield* Effect.flip(SeeLaterConfig.fromEnv(bad));
        expect(error._tag).toBe("SeeLaterConfigError");
      }
    }),
  );

  it.effect("the test layer is synthetic and overridable", () =>
    Effect.gen(function* () {
      const config = yield* SeeLaterConfig.SeeLaterConfig;
      expect(config).toEqual({
        webOrigin: "https://example.com",
        archiveAfterDays: 3,
      });
    }).pipe(Effect.provide(Testing.layerSeeLaterConfig({ archiveAfterDays: 3 }))),
  );
});

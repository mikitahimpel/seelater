import { describe, expect, it } from "@effect/vitest";
import * as Schema from "effect/Schema";
import * as SignInGroup from "../src/sign-in-group.ts";

// The iPhone app's Google sign-in: what `googleStart` and `googleExchange` accept.

const verifier = "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk";
const decodeStart = Schema.decodeUnknownSync(SignInGroup.GoogleStart);
const decodeExchange = Schema.decodeUnknownSync(SignInGroup.GoogleExchange);

describe("GoogleStart", () => {
  it("takes the app and its S256 challenge, both optional", () => {
    expect(decodeStart({})).toEqual({});
    const app = { app: "ios", codeChallenge: "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM" };
    expect(decodeStart(app)).toEqual(app);
  });

  it("refuses another app and a challenge that is not PKCE", () => {
    expect(() => decodeStart({ app: "android" })).toThrow();
    expect(() => decodeStart({ app: "ios", codeChallenge: "short" })).toThrow();
    expect(() => decodeStart({ app: "ios", codeChallenge: `${verifier}+` })).toThrow();
  });
});

describe("GoogleExchange", () => {
  const exchange = {
    code: "synthetic-handoff-code-0123456789abcdef0123",
    codeVerifier: verifier,
    deviceName: "Synthetic iPhone",
  };

  it("takes the code, the verifier and the new device's name", () => {
    expect(decodeExchange(exchange)).toEqual(exchange);
  });

  it("refuses a short verifier, a code with other characters and an empty name", () => {
    expect(() => decodeExchange({ ...exchange, codeVerifier: "short" })).toThrow();
    expect(() => decodeExchange({ ...exchange, code: "code with spaces and more" })).toThrow();
    expect(() => decodeExchange({ ...exchange, deviceName: "" })).toThrow();
  });

  it("sends the app back to its own URL scheme", () => {
    expect(new URL(SignInGroup.appCallbackUrl).protocol).toBe("seelater:");
  });
});

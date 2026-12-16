import * as AtomVue from "@effect/atom-vue";
import * as Clipboard from "@effect/platform-browser/Clipboard";
import * as ApiTesting from "@seelater/web-api-client/testing";
import { DOMWrapper, flushPromises, mount, RouterLinkStub } from "@vue/test-utils";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import type * as AtomRegistry from "effect/reactivity/AtomRegistry";
import { expect, vi } from "vitest";
import type { Component } from "vue";
import * as SettingsAtoms from "../src/settings-atoms.ts";
import * as Fixtures from "./fixtures.ts";

export const connectInfo = { mcpUrl: "https://mcp.example.com/mcp" };

export const settle = async () => {
  for (let i = 0; i < 5; i++) {
    await flushPromises();
    await new Promise((resolve) => setTimeout(resolve, 0));
  }
};

export interface Mounted {
  readonly wrapper: ReturnType<typeof mount>;
  readonly registry: AtomRegistry.AtomRegistry;
  readonly body: DOMWrapper<HTMLElement>;
  readonly calls: Array<string>;
  readonly copied: Array<string>;
  readonly click: (selector: string) => Promise<void>;
}

export const mountSection = async (
  section: Component,
  options: {
    readonly tokens?: Array<ReturnType<typeof Fixtures.token>>;
    readonly props?: Record<string, unknown>;
    readonly empty?: boolean;
    readonly failUpdate?: number;
    readonly silent?: boolean;
  } = {},
): Promise<Mounted> => {
  const calls: Array<string> = [];
  const copied: Array<string> = [];
  const devices = options.empty ? [] : [Fixtures.device("d1", "Work laptop")];
  const tokens = options.empty ? [] : [...(options.tokens ?? [Fixtures.token("t1", "d1")])];
  const registry = ApiTesting.makeRegistry(
    {
      "GET /devices": () => ApiTesting.json(devices),
      "GET /tokens": () => ApiTesting.json(tokens),
      "GET /devices/activity": () => ApiTesting.json([]),
      "GET /connect/info": () => ApiTesting.json(connectInfo),
      "GET /tabs": () => {
        if (options.empty) return ApiTesting.json({ devices: [] });
        const answer = Fixtures.reports([["d1", "2026-01-05T00:00:00.000Z"]]);
        if (!options.silent) return ApiTesting.json(answer);
        const silent = { silent: true, lastSeenAt: "2025-11-22T09:00:00.000Z" };
        return ApiTesting.json({
          devices: answer.devices.map((entry) => ({ ...entry, ...silent })),
        });
      },
      "DELETE /devices/:id": (_, { id }) => {
        calls.push(`remove ${id}`);
        devices.splice(
          devices.findIndex((device) => device.id === id),
          1,
        );
        return new Response(null, { status: 204 });
      },
      "POST /tokens": (request) => {
        const { deviceId } = Fixtures.body(request) as { deviceId: string };
        calls.push(`create token ${deviceId}`);
        tokens.push(Fixtures.token("t2", deviceId));
        return ApiTesting.json(Fixtures.created("t2", deviceId), 201);
      },
      "PATCH /devices/:id": (request, { id }) => {
        const { mode } = Fixtures.body(request) as { mode: string };
        calls.push(`set ${id} ${mode}`);
        if (options.failUpdate !== undefined) {
          return ApiTesting.json({ _tag: "NotFound", resource: "device", id }, options.failUpdate);
        }
        const index = devices.findIndex((device) => device.id === id);
        devices[index] = { ...devices[index]!, mode };
        return ApiTesting.json(devices[index]);
      },
      "DELETE /tokens/:id": (_, { id }) => {
        calls.push(`revoke ${id}`);
        tokens[0] = { ...tokens[0]!, revokedAt: "2026-01-03T00:00:00.000Z" };
        return new Response(null, { status: 204 });
      },
    },
    {
      initialValues: [
        [
          SettingsAtoms.clipboard,
          Layer.succeed(Clipboard.Clipboard)(
            Clipboard.make({
              read: Effect.succeed([]),
              readString: Effect.succeed(""),
              write: () => Effect.void,
              writeString: (text) => Effect.sync(() => void copied.push(text)),
            }),
          ),
        ],
      ],
    },
  );
  const wrapper = mount(section, {
    attachTo: "body",
    props: options.props ?? {},
    global: { provide: { [AtomVue.registryKey]: registry }, stubs: { RouterLink: RouterLinkStub } },
  });
  const body = new DOMWrapper(wrapper.element.ownerDocument.body);
  await settle();
  await vi.waitFor(() => expect(body.find("[aria-busy=true]").exists()).toBe(false));
  const click = async (selector: string) => {
    await body.find(selector).trigger("click");
    await settle();
  };
  return { wrapper, registry, body, calls, copied, click };
};

import * as PlatformTesting from "@seelater/web-platform/testing";
import * as Effect from "effect/Effect";
import type * as HttpClient from "effect/http/HttpClient";
import type * as HttpClientRequest from "effect/http/HttpClientRequest";
import type * as Layer from "effect/Layer";
import type * as Atom from "effect/reactivity/Atom";
import * as AtomRegistry from "effect/reactivity/AtomRegistry";
import * as ApiBaseUrl from "./api-base-url.ts";
import * as SeeLaterApiClient from "./seelater-api-client.ts";

export type Handler = (
  request: HttpClientRequest.HttpClientRequest,
  params: Readonly<Record<string, string>>,
) => Response | Effect.Effect<Response>;

export type Routes = Readonly<Record<string, Handler>>;

const compile = (routes: Routes) =>
  Object.entries(routes).map(([key, handler]) => {
    const [method = "", path = ""] = key.split(" ");
    const names: Array<string> = [];
    const source = path.replace(/:([^/]+)/g, (_, name: string) => {
      names.push(name);
      return "([^/]+)";
    });
    return { method, pattern: new RegExp(`^${source}$`), names, handler };
  });

const basePath = new URL(ApiBaseUrl.fromEnv, "http://localhost").pathname.replace(/\/$/, "");

export const layer = (routes: Routes): Layer.Layer<HttpClient.HttpClient> => {
  const compiled = compile(routes);
  return PlatformTesting.layerHttpClient((request) =>
    Effect.suspend(() => {
      const url = new URL(request.url, "http://localhost").pathname;
      const pathname =
        basePath !== "" && (url === basePath || url.startsWith(`${basePath}/`))
          ? url.slice(basePath.length) || "/"
          : url;
      for (const route of compiled) {
        const match = route.method === request.method ? route.pattern.exec(pathname) : null;
        if (match === null) continue;
        const params = Object.fromEntries(
          route.names.map((name, i) => [name, decodeURIComponent(match[i + 1] ?? "")]),
        );
        const response = route.handler(request, params);
        return Effect.isEffect(response) ? response : Effect.succeed(response);
      }
      return Effect.succeed(new Response(null, { status: 404 }));
    }),
  );
};

export const makeRegistry = (
  routes: Routes,
  options?: {
    readonly initialValues?: Iterable<readonly [Atom.Atom<any>, any]>;
  },
): AtomRegistry.AtomRegistry =>
  AtomRegistry.make({
    initialValues: [
      [SeeLaterApiClient.transport, layer(routes)],
      ...(options?.initialValues ?? []),
    ],
  });

export const json = (body: unknown, status = 200): Response => Response.json(body, { status });

export const unauthorized = (message = "Not signed in"): Response =>
  json({ _tag: "Unauthorized", message }, 401);

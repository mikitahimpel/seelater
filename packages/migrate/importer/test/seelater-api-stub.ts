import * as Links from "@seelater/contracts-api/links";
import * as Security from "@seelater/contracts-api/security";
import * as Errors from "@seelater/contracts-domain/errors";
import type * as Link from "@seelater/contracts-domain/link";
import * as User from "@seelater/contracts-domain/user";
import { Context, DateTime, Effect, Layer, Redacted } from "effect";
import { FetchHttpClient, HttpRouter, HttpServer } from "effect/http";
import { HttpApi, HttpApiBuilder } from "effect/http-api";
import * as SeeLaterApiClient from "../src/seelater-api-client.ts";

export const token = "synthetic-migrate-token";

const baseUrl = "https://api.example.com";
const now = DateTime.makeUnsafe("2026-01-02T03:04:05.000Z");

export type Answer = "ok" | "rate-limited" | "server-error";

export class StubApi extends Context.Service<
  StubApi,
  {
    readonly links: Effect.Effect<ReadonlyArray<Link.Link>>;
    readonly calls: Effect.Effect<ReadonlyArray<number>>;
  }
>()("@seelater/migrate-importer/test/StubApi") {}

class LinksApi extends HttpApi.make("seelater").add(Links.LinksGroup) {}

const AuthorizationStub = Layer.succeed(
  Security.Authorization,
  Security.Authorization.of({
    bearer: (handler, { credential }) =>
      Redacted.value(credential) === token
        ? handler.pipe(
            Effect.provideService(Security.CurrentPrincipal, { kind: "user" }),
            Effect.provideService(Security.CurrentUser, {
              id: User.UserId.make("owner"),
              role: "owner",
            }),
          )
        : Effect.fail(new Errors.Unauthorized({ message: "Invalid token" })),
    session: () => Effect.fail(new Errors.Unauthorized({ message: "No session" })),
  }),
);

const unsupported = Effect.die(new Error("The stub api only implements saveBatch"));

export const layer = (
  options: { readonly answers?: ReadonlyArray<Answer>; readonly token?: string } = {},
): Layer.Layer<SeeLaterApiClient.SeeLaterApiClient | StubApi> =>
  Layer.unwrap(
    Effect.gen(function* () {
      const links = new Map<string, Link.Link>();
      const calls: Array<number> = [];
      const answers = [...(options.answers ?? [])];

      const store = (input: Link.SaveLinkInput): Link.Link => {
        const known = links.get(input.url);
        if (known !== undefined) return known;
        const link: Link.Link = {
          id: `link-${links.size + 1}` as Link.LinkId,
          url: input.url,
          canonicalUrl: input.url,
          title: input.title ?? null,
          status: "new",
          type: null,
          summary: null,
          language: null,
          tags: [],
          sourceDeviceId: null,
          createdAt: now,
          imageUrl: null,
          author: null,
          enrichedAt: null,
        };
        links.set(input.url, link);
        return link;
      };

      const group = HttpApiBuilder.group(LinksApi, "links", (handlers) =>
        handlers
          .handle("saveBatch", ({ payload }) => {
            calls.push(payload.links.length);
            const answer = answers.shift() ?? "ok";
            if (answer === "rate-limited") {
              return Effect.fail(new Errors.RateLimited({ retryAfterSeconds: 0 }));
            }
            if (answer === "server-error") return Effect.die(new Error("synthetic outage"));
            return Effect.succeed({ links: payload.links.map(store) });
          })
          .handle("save", () => unsupported)
          .handle("list", () => unsupported)
          .handle("get", () => unsupported)
          .handle("update", () => unsupported)
          .handle("remove", () => unsupported)
          .handle("spaces", () => unsupported),
      );

      const app = HttpApiBuilder.layer(LinksApi).pipe(
        Layer.provide(group),
        Layer.provide(AuthorizationStub),
        Layer.provide(HttpServer.layerServices),
      );
      const web = yield* Effect.acquireRelease(
        Effect.sync(() => HttpRouter.toWebHandler(app, { disableLogger: true })),
        (web) => Effect.promise(() => web.dispose()),
      );

      const httpClient = FetchHttpClient.layer.pipe(
        Layer.provide(
          Layer.succeed(FetchHttpClient.Fetch)(((input, init) =>
            web.handler(new Request(input, init))) as typeof globalThis.fetch),
        ),
      );
      return SeeLaterApiClient.layer({
        baseUrl,
        token: Redacted.make(options.token ?? token),
      }).pipe(
        Layer.provide(httpClient),
        Layer.merge(
          Layer.succeed(StubApi, {
            links: Effect.sync(() => [...links.values()]),
            calls: Effect.sync(() => [...calls]),
          }),
        ),
      );
    }),
  );

import * as Api from "@seelater/contracts-api/api";
import * as InternalApi from "@seelater/contracts-api/internal-api";
import * as ApiToken from "@seelater/contracts-domain/api-token";
import * as Security from "@seelater/contracts-api/security";
import * as Command from "@seelater/contracts-domain/command";
import * as Device from "@seelater/contracts-domain/device";
import * as Digest from "@seelater/contracts-domain/digest";
import * as Errors from "@seelater/contracts-domain/errors";
import * as Link from "@seelater/contracts-domain/link";
import type * as Space from "@seelater/contracts-domain/space";
import * as Tab from "@seelater/contracts-domain/tab";
import type * as Tag from "@seelater/contracts-domain/tag";
import * as User from "@seelater/contracts-domain/user";
import { Context, DateTime, Effect, Layer, Option, Redacted } from "effect";
import { HttpRouter, HttpServer } from "effect/http";
import { HttpApiBuilder } from "effect/http-api";
import * as ApiClient from "./api-client.ts";

export const apiToken = "synthetic-mcp-token";

export const userId = User.UserId.make("owner");

export const now = DateTime.makeUnsafe("2026-01-02T03:04:05.000Z");

export interface Seed {
  readonly links?: ReadonlyArray<Link.Link>;
  readonly devices?: ReadonlyArray<Device.Device>;
  readonly snapshots?: ReadonlyArray<Tab.TabsSnapshot>;
  readonly digest?: Digest.Digest;
}

export class TestApi extends Context.Service<
  TestApi,
  {
    readonly links: Effect.Effect<ReadonlyArray<Link.Link>>;
    readonly commands: Effect.Effect<ReadonlyArray<Command.Command>>;
    readonly mintedTokens: Effect.Effect<ReadonlyArray<{ readonly token: string }>>;
    readonly activeTokens: Effect.Effect<ReadonlyArray<string>>;
    readonly revokeToken: (token: string) => Effect.Effect<void>;
  }
>()("@seelater/mcp-platform/TestApi") {}

interface State {
  readonly links: Map<Link.LinkId, Link.Link>;
  readonly devices: Map<Device.DeviceId, Device.Device>;
  readonly snapshots: Map<Device.DeviceId, Tab.TabsSnapshot>;
  readonly commands: Map<Command.CommandId, Command.Command>;
  digest: Digest.Digest | undefined;
  readonly activeTokens: Set<string>;
  readonly minted: Array<{ readonly token: string }>;
}

const makeState = (seed: Seed): State => ({
  links: new Map(seed.links?.map((link) => [link.id, link])),
  devices: new Map(seed.devices?.map((device) => [device.id, device])),
  snapshots: new Map(seed.snapshots?.map((snapshot) => [snapshot.deviceId, snapshot])),
  commands: new Map(),
  digest: seed.digest,
  activeTokens: new Set([apiToken]),
  minted: [],
});

export const makeLink = (
  fields: Pick<Link.Link, "id" | "url"> & Partial<Link.Link>,
): Link.Link => ({
  canonicalUrl: null,
  title: null,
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
  ...fields,
});

const notFound = (resource: string, id: string) => new Errors.NotFound({ resource, id });

const findIn = <K extends string, V>(map: Map<K, V>, resource: string, id: K) =>
  Option.fromNullishOr(map.get(id)).pipe(
    Effect.fromOption,
    Effect.mapError(() => notFound(resource, id)),
  );

const authorizationStub = (state: State) =>
  Layer.succeed(
    Security.Authorization,
    Security.Authorization.of({
      bearer: (handler, { credential }) =>
        state.activeTokens.has(Redacted.value(credential))
          ? handler.pipe(
              Effect.provideService(Security.CurrentPrincipal, { kind: "user" }),
              Effect.provideService(Security.CurrentUser, { id: userId, role: "owner" }),
            )
          : Effect.fail(new Errors.Unauthorized({ message: "Invalid token" })),
      session: () => Effect.fail(new Errors.Unauthorized({ message: "No session" })),
    }),
  );

const internalGroup = (state: State) =>
  HttpApiBuilder.group(InternalApi.InternalApi, "internal", (handlers) =>
    handlers.handle("createMcpTokenForSession", ({ payload }) => {
      if (payload.session !== webSession) {
        return Effect.fail(new Errors.Unauthorized({ message: "Unknown session" }));
      }
      return Effect.sync(() => {
        const token = `synthetic-minted-token-${state.minted.length + 1}`;
        state.minted.push({ token });
        state.activeTokens.add(token);
        return {
          id: ApiToken.ApiTokenId.make(`token-${state.minted.length}`),
          deviceId: null,
          name: ApiToken.mcpTokenName,
          createdAt: now,
          revokedAt: null,
          token: Redacted.make(token),
          userId,
        };
      });
    }),
  );

export const webSession = "synthetic-web-session";

const unsupported = (endpoint: string) =>
  Effect.die(new Error(`The fake api does not implement ${endpoint}`));

const groups = (state: State) => {
  const store = (link: Link.Link) => {
    state.links.set(link.id, link);
    return link;
  };
  const save = (input: Link.SaveLinkInput) =>
    store(
      makeLink({
        id: Link.LinkId.make(`link-${state.links.size + 1}`),
        url: input.url,
        title: input.title ?? null,
        tags: input.tags ?? [],
        space: input.space ?? null,
      }),
    );
  const takesCommands = (device: Device.Device) =>
    device.kind === "zen" && device.mode === "control";
  const queue = (deviceId: Device.DeviceId, payload: Command.CommandPayload) => {
    const command: Command.Command = {
      id: Command.CommandId.make(`command-${state.commands.size + 1}`),
      deviceId,
      payload,
      status: "pending",
      createdAt: now,
      completedAt: null,
    };
    state.commands.set(command.id, command);
    return command;
  };
  const matches = (
    link: Link.Link,
    query: {
      readonly type?: Link.LinkType;
      readonly tag?: Tag.TagName;
      readonly space?: string;
    },
  ) =>
    (query.type === undefined || link.type === query.type) &&
    (query.tag === undefined || link.tags.includes(query.tag)) &&
    (query.space === undefined || link.space?.name.toLowerCase() === query.space.toLowerCase());

  const spaces = () => {
    const byKey = new Map<string, { space: Space.Space; linkCount: number }>();
    for (const link of state.links.values()) {
      if (link.space == null) continue;
      const key = link.space.name.toLowerCase();
      byKey.set(key, { space: link.space, linkCount: (byKey.get(key)?.linkCount ?? 0) + 1 });
    }
    return [...byKey.values()]
      .sort((a, b) => b.linkCount - a.linkCount)
      .map(({ space, linkCount }) => ({ ...space, linkCount }));
  };

  const links = HttpApiBuilder.group(Api.SeeLaterApi, "links", (handlers) =>
    handlers
      .handle("save", ({ payload }) => Effect.sync(() => ({ ...save(payload), created: true })))
      .handle("saveBatch", ({ payload }) => Effect.sync(() => ({ links: payload.links.map(save) })))
      .handle("list", ({ query }) =>
        Effect.sync(() => {
          const all = [...state.links.values()].filter(
            (link) =>
              matches(link, query) &&
              (query.status === undefined || link.status === query.status) &&
              (query.seen === undefined || (link.status !== "new") === query.seen) &&
              (query.done === undefined || (link.status === "done") === query.done),
          );
          const start = query.cursor === undefined ? 0 : Number(query.cursor);
          const end = start + (query.limit ?? 20);
          return {
            items: all.slice(start, end),
            nextCursor: end < all.length ? String(end) : null,
          };
        }),
      )
      .handle("spaces", () => Effect.sync(() => ({ spaces: spaces() })))
      .handle("get", ({ params }) => findIn(state.links, "link", params.id))
      .handle("update", ({ params, payload }) =>
        Effect.map(findIn(state.links, "link", params.id), (link) =>
          store({ ...link, ...payload }),
        ),
      )
      .handle("remove", ({ params }) =>
        Effect.map(findIn(state.links, "link", params.id), (link) => {
          state.links.delete(link.id);
        }),
      ),
  );

  const search = HttpApiBuilder.group(Api.SeeLaterApi, "search", (handlers) =>
    handlers.handle("search", ({ query }) =>
      Effect.sync(() => {
        const q = query.q.toLowerCase();
        const hits = [...state.links.values()]
          .filter(
            (link) =>
              matches(link, query) &&
              [link.title, link.url, link.summary].some((text) => text?.toLowerCase().includes(q)),
          )
          .map((link, index, all) => ({ link, score: all.length - index }));
        return { hits };
      }),
    ),
  );

  const tabs = HttpApiBuilder.group(Api.SeeLaterApi, "tabs", (handlers) =>
    handlers
      .handle("report", ({ params, payload }) =>
        Effect.map(findIn(state.devices, "device", params.id), (device) => {
          state.snapshots.set(device.id, { deviceId: device.id, ...payload });
        }),
      )
      .handle("list", () =>
        Effect.sync(() => ({
          devices: [...state.devices.values()].map((device) => ({
            device,
            snapshot: state.snapshots.get(device.id) ?? null,
          })),
        })),
      )
      .handle("topics", () => Effect.succeed({ topics: [] }))
      .handle("archive", ({ payload }) =>
        Effect.map(findIn(state.devices, "device", payload.deviceId), (device) => {
          const saved = save(
            payload.title === undefined
              ? { url: payload.url }
              : { url: payload.url, title: payload.title },
          );
          return {
            link: saved.status === "new" ? store({ ...saved, status: "done" }) : saved,
            command: takesCommands(device)
              ? queue(device.id, { kind: "close-tab", url: payload.url })
              : null,
          };
        }),
      ),
  );

  const devices = HttpApiBuilder.group(Api.SeeLaterApi, "devices", (handlers) =>
    handlers
      .handle("list", () => Effect.sync(() => [...state.devices.values()]))
      .handle("activity", () => unsupported("devices.activity"))
      .handle("register", () => unsupported("devices.register"))
      .handle("update", () => unsupported("devices.update"))
      .handle("remove", () => unsupported("devices.remove"))
      .handle("sendCommand", ({ params, payload }) =>
        Effect.flatMap(findIn(state.devices, "device", params.id), (device) =>
          takesCommands(device)
            ? Effect.succeed(queue(device.id, payload))
            : Effect.fail(new Errors.Conflict({ message: `${device.name} is view only` })),
        ),
      )
      .handle("listCommands", ({ params, query }) =>
        Effect.map(findIn(state.devices, "device", params.id), (device) =>
          [...state.commands.values()].filter(
            (command) =>
              command.deviceId === device.id &&
              (query.status === undefined || command.status === query.status),
          ),
        ),
      )
      .handle("ackCommand", () => unsupported("devices.ackCommand")),
  );

  const tokens = HttpApiBuilder.group(Api.SeeLaterApi, "tokens", (handlers) =>
    handlers
      .handle("list", () => unsupported("tokens.list"))
      .handle("create", () => unsupported("tokens.create"))
      .handle("revoke", ({ params }) =>
        Effect.gen(function* () {
          const minted = state.minted[Number(params.id.replace(/^token-/, "")) - 1];
          if (minted === undefined || !state.activeTokens.has(minted.token)) {
            return yield* new Errors.NotFound({ resource: "token", id: params.id });
          }
          state.activeTokens.delete(minted.token);
        }),
      ),
  );

  const auth = HttpApiBuilder.group(Api.SeeLaterApi, "auth", (handlers) =>
    handlers
      .handle("me", () =>
        Effect.gen(function* () {
          return yield* Security.CurrentPrincipal;
        }),
      )
      .handle("logout", () => unsupported("auth.logout")),
  );

  const digest = HttpApiBuilder.group(Api.SeeLaterApi, "digest", (handlers) =>
    handlers.handle("latest", () =>
      state.digest === undefined
        ? Effect.fail(notFound("digest", "latest"))
        : Effect.succeed(state.digest),
    ),
  );

  const pairings = HttpApiBuilder.group(Api.SeeLaterApi, "pairings", (handlers) =>
    handlers
      .handle("approve", () => unsupported("pairings.approve"))
      .handle("claim", () => unsupported("pairings.claim")),
  );

  const connect = HttpApiBuilder.group(Api.SeeLaterApi, "connect", (handlers) =>
    handlers.handle("info", () => unsupported("connect.info")),
  );

  const events = HttpApiBuilder.group(Api.SeeLaterApi, "events", (handlers) =>
    handlers.handle("stream", () => unsupported("events.stream")),
  );

  const members = HttpApiBuilder.group(Api.SeeLaterApi, "members", (handlers) =>
    handlers
      .handle("me", () => unsupported("members.me"))
      .handle("list", () => unsupported("members.list"))
      .handle("remove", () => unsupported("members.remove")),
  );

  const invites = HttpApiBuilder.group(Api.SeeLaterApi, "invites", (handlers) =>
    handlers
      .handle("list", () => unsupported("invites.list"))
      .handle("create", () => unsupported("invites.create"))
      .handle("revoke", () => unsupported("invites.revoke"))
      .handle("check", () => unsupported("invites.check")),
  );

  const signIn = HttpApiBuilder.group(Api.SeeLaterApi, "signIn", (handlers) =>
    handlers
      .handle("providers", () => unsupported("signIn.providers"))
      .handle("passkeyOptions", () => unsupported("signIn.passkeyOptions"))
      .handle("passkeySignIn", () => unsupported("signIn.passkeySignIn"))
      .handle("passkeySignUpOptions", () => unsupported("signIn.passkeySignUpOptions"))
      .handle("passkeySignUp", () => unsupported("signIn.passkeySignUp"))
      .handle("googleStart", () => unsupported("signIn.googleStart"))
      .handle("googleCallback", () => unsupported("signIn.googleCallback"))
      .handle("googleExchange", () => unsupported("signIn.googleExchange"))
      .handle("methods", () => unsupported("signIn.methods"))
      .handle("passkeyAddOptions", () => unsupported("signIn.passkeyAddOptions"))
      .handle("passkeyAdd", () => unsupported("signIn.passkeyAdd"))
      .handle("passkeyRemove", () => unsupported("signIn.passkeyRemove"))
      .handle("googleLink", () => unsupported("signIn.googleLink"))
      .handle("accountRemove", () => unsupported("signIn.accountRemove")),
  );

  return Layer.mergeAll(
    links,
    search,
    tabs,
    devices,
    tokens,
    auth,
    digest,
    pairings,
    connect,
    events,
    members,
    invites,
    signIn,
  );
};

const makeFetcher = (handler: (request: Request) => Promise<Response>): Fetcher => ({
  fetch: (input, init) => handler(new Request(input, init)),
  connect: () => {
    throw new Error("The fake api binding does not support connect()");
  },
});

export const layerFetcher = (seed: Seed = {}): Layer.Layer<FetcherService | TestApi> =>
  Layer.effectContext(
    Effect.gen(function* () {
      const state = makeState(seed);
      const app = Layer.mergeAll(
        HttpApiBuilder.layer(Api.SeeLaterApi).pipe(
          Layer.provide(groups(state)),
          Layer.provide(authorizationStub(state)),
        ),
        HttpApiBuilder.layer(InternalApi.InternalApi).pipe(Layer.provide(internalGroup(state))),
      ).pipe(Layer.provide(HttpServer.layerServices));
      const web = yield* Effect.acquireRelease(
        Effect.sync(() => HttpRouter.toWebHandler(app, { disableLogger: true })),
        (web) => Effect.promise(() => web.dispose()),
      );
      return Context.make(FetcherService, makeFetcher(web.handler)).pipe(
        Context.add(TestApi, {
          links: Effect.sync(() => [...state.links.values()]),
          commands: Effect.sync(() => [...state.commands.values()]),
          mintedTokens: Effect.sync(() => [...state.minted]),
          activeTokens: Effect.sync(() => [...state.activeTokens]),
          revokeToken: (token) =>
            Effect.sync(() => {
              state.activeTokens.delete(token);
            }),
        }),
      );
    }),
  );

export class FetcherService extends Context.Service<FetcherService, Fetcher>()(
  "@seelater/mcp-platform/testing/Fetcher",
) {}

export const layer = (seed: Seed = {}): Layer.Layer<ApiClient.SeeLaterApiClient | TestApi> =>
  Layer.unwrap(
    Effect.gen(function* () {
      const API = yield* FetcherService;
      return ApiClient.layer({ API }, { token: Redacted.make(apiToken) });
    }),
  ).pipe(Layer.provideMerge(layerFetcher(seed)));

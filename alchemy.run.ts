import * as Cloudflare from "@alchemy.run/cloudflare";
import * as BuildMemo from "@seelater/web/build-memo";
import * as Alchemy from "alchemy";
import * as D1State from "./alchemy-d1-state.ts";
import * as State from "alchemy/State";
import * as Config from "effect/Config";
import * as Effect from "effect/Effect";
import * as FileSystem from "effect/FileSystem";
import * as FetchHttpClient from "effect/http/FetchHttpClient";
import * as HttpClient from "effect/http/HttpClient";
import * as HttpClientRequest from "effect/http/HttpClientRequest";
import * as HttpIncomingMessage from "effect/http/HttpIncomingMessage";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Path from "effect/Path";
import * as Redacted from "effect/Redacted";
import * as Schema from "effect/Schema";

const PROD_DOMAIN = "app.seelater.link";

const PROD_FORMER_DOMAINS = ["stash.mikitahimpel.com"];

const PROD_NAMES = {
  Database: "stash-Database-prod-mf7bdmx2cin6nqko",
  EnrichmentQueue: "stash-enrichmentqueue-prod-xr6su4vb2weizt5f",
  OAuthState: "stash-OAuthState-prod-wtlexz4tokrclmex",
  Kv: "stash-Kv-prod-ddgdjqdf2o62pk44",
  Blobs: "stash-blobs-prod-c44vgsaqvuv5q444",
  Vectors: "stash-vectors-prod-7xiz3wsxkfqiiid4",
} as const;

const LANDING_DOMAIN = "seelater.link";

const state = Layer.unwrap(
  Effect.gen(function* () {
    const stage = yield* Alchemy.Stage;
    const dev = yield* Alchemy.ALCHEMY_DEV;
    return stage === "prod" && !dev
      ? (D1State.d1State({ databaseName: "stash-alchemy-state" }) as Layer.Layer<
          State.State,
          never,
          HttpClient.HttpClient | FileSystem.FileSystem | Path.Path
        >)
      : State.localState();
  }).pipe(Effect.orDie),
);

export default Alchemy.Stack(
  "stash",
  {
    providers: Cloudflare.providers(),
    state,
  },
  Effect.gen(function* () {
    const port = yield* Config.Port("SEELATER_API_PORT").pipe(Config.withDefault(8787));
    const host = yield* Config.String("SEELATER_API_HOST").pipe(Config.withDefault("0.0.0.0"));
    const webPort = yield* Config.Port("SEELATER_WEB_PORT").pipe(Config.withDefault(8791));
    const webHost = yield* Config.String("SEELATER_WEB_HOST").pipe(Config.withDefault("0.0.0.0"));
    const dev = yield* Alchemy.ALCHEMY_DEV;
    const stage = yield* Alchemy.Stage;
    const ownerEmail = yield* Config.option(Config.String("OWNER_EMAIL"));
    const googleClientId = yield* Config.option(Config.String("GOOGLE_CLIENT_ID"));
    const googleClientSecret = yield* Config.option(Config.Redacted("GOOGLE_CLIENT_SECRET"));
    const googleFakeIdp = dev
      ? yield* Config.option(Config.String("GOOGLE_FAKE_IDP"))
      : Option.none<string>();
    const appleTeamId = yield* Config.option(Config.String("APPLE_TEAM_ID"));
    const appleBundleId = yield* Config.option(Config.String("APPLE_BUNDLE_ID"));
    const mcpPort = yield* Config.Port("SEELATER_MCP_PORT").pipe(Config.withDefault(8790));
    const anthropicApiKey = dev
      ? Option.none<Redacted.Redacted<string>>()
      : yield* Config.option(Config.Redacted("ANTHROPIC_API_KEY"));

    const workerName = (role: string) =>
      stage === "prod"
        ? `stash-${role}`
        : `stash-${role}-${stage.toLowerCase().replace(/[^a-z0-9-]/g, "-")}`;
    const named = (role: string) => (dev ? {} : { name: workerName(role) });
    const domain = dev
      ? Option.none<string>()
      : Option.filter(
          yield* Config.option(
            stage === "prod"
              ? Config.String("SEELATER_DOMAIN").pipe(Config.withDefault(PROD_DOMAIN))
              : Config.String("SEELATER_DOMAIN"),
          ),
          (name) => name !== "",
        );
    const usesProdDomain = stage === "prod" && Option.contains(domain, PROD_DOMAIN);
    const formerDomains = usesProdDomain ? PROD_FORMER_DOMAINS : [];
    const origins: {
      readonly web: string;
      readonly mcp: string;
      readonly mcpLegacy?: ReadonlyArray<string>;
    } = dev
      ? {
          web: yield* Config.String("STASH_WEB_ORIGIN").pipe(
            Config.withDefault("http://localhost:5173"),
          ),
          mcp: yield* Config.String("SEELATER_MCP_ORIGIN").pipe(
            Config.withDefault(`http://localhost:${mcpPort}`),
          ),
        }
      : yield* Effect.gen(function* () {
          const subdomain = yield* workersSubdomain;
          const workersDev = (role: string) =>
            `https://${workerName(role)}.${subdomain}.workers.dev`;
          if (Option.isSome(domain)) {
            const origin = `https://${domain.value}`;
            const formerOrigins = formerDomains.map((name) => `https://${name}`);
            return { web: origin, mcp: origin, mcpLegacy: [workersDev("mcp"), ...formerOrigins] };
          }
          return {
            web: yield* Config.String("STASH_WEB_ORIGIN").pipe(
              Config.withDefault(workersDev("web")),
            ),
            mcp: yield* Config.String("SEELATER_MCP_ORIGIN").pipe(
              Config.withDefault(workersDev("mcp")),
            ),
          };
        });
    const optional = <K extends string, A>(key: K, value: Option.Option<A>) =>
      Option.match(value, {
        onNone: () => ({}),
        onSome: (a) => ({ [key]: a }),
      }) as { readonly [P in K]?: A };

    const prodName = <K extends keyof typeof PROD_NAMES>(id: K, key: "name" | "title" = "name") =>
      stage === "prod" && !dev ? { [key]: PROD_NAMES[id] } : {};

    const db = yield* Cloudflare.D1.Database("Database", {
      migrations: "./apps/api/migrations",
      ...prodName("Database"),
    });
    const queue = yield* Cloudflare.Queues.Queue("EnrichmentQueue", prodName("EnrichmentQueue"));
    const oauthState = yield* Cloudflare.KV.Namespace(
      "OAuthState",
      prodName("OAuthState", "title"),
    );
    const kv = yield* Cloudflare.KV.Namespace("Kv", prodName("Kv", "title"));
    const blobs = yield* Cloudflare.R2.Bucket("Blobs", prodName("Blobs"));
    const vectors = dev
      ? undefined
      : yield* Cloudflare.Vectorize.Index("Vectors", {
          dimensions: 1024,
          metric: "cosine",
          ...prodName("Vectors"),
        });
    const vectorsUserIndex =
      vectors === undefined
        ? undefined
        : yield* Cloudflare.Vectorize.MetadataIndex("VectorsUserIndex", {
            indexName: vectors.indexName,
            propertyName: "userId",
            indexType: "string",
          });

    const api = yield* Cloudflare.Worker("Api", {
      main: "./apps/api/src/worker.ts",
      ...named("api"),
      env: {
        DB: db,
        ENRICHMENT_QUEUE: queue,
        KV: kv,
        BLOBS: blobs,
        LINK_EVENTS: Cloudflare.DurableObject("LinkEvents"),
        ...(vectors === undefined || vectorsUserIndex === undefined
          ? {}
          : {
              VECTORS: vectors,
              AI: Cloudflare.Workers.AI(),
              VECTORS_USER_PROPERTY: vectorsUserIndex.propertyName,
            }),
        WEB_ORIGIN: origins.web,
        MCP_ORIGIN: origins.mcp,
        ...optional("OWNER_EMAIL", ownerEmail),
        ...optional("GOOGLE_CLIENT_ID", googleClientId),
        ...optional("GOOGLE_CLIENT_SECRET", googleClientSecret),
        ...optional("GOOGLE_FAKE_IDP", googleFakeIdp),
        ...optional("ANTHROPIC_API_KEY", anthropicApiKey),
        SMOKE_ROUTES: dev ? "on" : "off",
      },
      crons: ["0 3 * * *", "0 6 * * 1", "0 * * * *"],
      dev: { host, port, strictPort: true },
    });

    yield* Cloudflare.Queues.Consumer("EnrichmentConsumer", {
      queueId: queue.queueId,
      scriptName: api.workerName,
      settings: { batchSize: 10, maxWaitTimeMs: 1000 },
    });

    const mcp = yield* Cloudflare.Worker("Mcp", {
      main: "./apps/mcp/src/worker.ts",
      ...named("mcp"),
      env: {
        API: Cloudflare.WorkerEntrypoint(api, "InternalApi"),
        OAUTH_KV: oauthState,
        MCP_ORIGIN: origins.mcp,
        WEB_ORIGIN: origins.web,
        ...optional(
          "MCP_LEGACY_ORIGINS",
          Option.map(Option.fromNullishOr(origins.mcpLegacy), (list) => list.join(",")),
        ),
      },
      dev: { host, port: mcpPort, strictPort: true },
    });

    const web = yield* Cloudflare.Website.StaticSite("Web", {
      cwd: "./apps/web",
      command: dev ? "pnpm run build" : "pnpm run build:deploy",
      outdir: "dist",
      main: "./apps/web/src/web-worker.ts",
      ...named("web"),
      env: {
        API: api,
        ...(Option.isSome(domain) ? { MCP: mcp } : {}),
        STASH_WEB_ORIGIN: origins.web,
        ...(formerDomains.length > 0 ? { STASH_FORMER_HOSTS: formerDomains.join(",") } : {}),
        ...optional("APPLE_TEAM_ID", appleTeamId),
        ...optional("APPLE_BUNDLE_ID", appleBundleId),
      },
      ...(Option.isSome(domain)
        ? { domain: { name: domain.value, aliases: [...formerDomains] } }
        : {}),
      assets: {
        notFoundHandling: "single-page-application",
        runWorkerFirst: ["/*", "!/assets/*", "!/downloads/*"],
      },
      memo: { include: BuildMemo.include(dev), lockfile: true },
      dev: { host: webHost, port: webPort },
    });

    const landingDomain = dev
      ? Option.none<string>()
      : Option.filter(
          yield* Config.option(
            stage === "prod"
              ? Config.String("LANDING_DOMAIN").pipe(Config.withDefault(LANDING_DOMAIN))
              : Config.String("LANDING_DOMAIN"),
          ),
          (name) => name !== "",
        );
    const landingPort = yield* Config.Port("SEELATER_LANDING_PORT").pipe(Config.withDefault(8792));
    yield* Cloudflare.Website.StaticSite("Landing", {
      cwd: "./apps/landing",
      command: "pnpm run build",
      outdir: "dist",
      ...named("landing"),
      ...(Option.isSome(landingDomain) ? { domain: landingDomain.value } : {}),
      memo: {
        include: ["**/*", "../../packages/config/design-tokens/tokens.css"],
        lockfile: true,
      },
      dev: { host: webHost, port: landingPort },
    });

    return {
      url: api.url,
      mcpUrl: Option.isSome(domain) ? origins.mcp : mcp.url,
      webUrl: web.url,
    };
  }),
);

const workersSubdomain = Effect.gen(function* () {
  const configured = yield* Config.option(Config.String("CLOUDFLARE_WORKERS_SUBDOMAIN"));
  if (Option.isSome(configured) && configured.value !== "") return configured.value;
  const accountId = yield* Config.String("CLOUDFLARE_ACCOUNT_ID");
  const apiToken = yield* Config.Redacted("CLOUDFLARE_API_TOKEN");
  const client = (yield* HttpClient.HttpClient).pipe(HttpClient.filterStatusOk);
  const response = yield* client.execute(
    HttpClientRequest.get(
      `https://api.cloudflare.com/client/v4/accounts/${accountId}/workers/subdomain`,
    ).pipe(HttpClientRequest.bearerToken(Redacted.value(apiToken))),
  );
  const body = yield* HttpIncomingMessage.schemaBodyJson(SubdomainResponse)(response);
  return body.result.subdomain;
}).pipe(
  Effect.provide(FetchHttpClient.layer),
  Effect.mapError(
    () =>
      new Error(
        "Could not read the account's workers.dev subdomain. Set CLOUDFLARE_WORKERS_SUBDOMAIN, " +
          "or CLOUDFLARE_ACCOUNT_ID and CLOUDFLARE_API_TOKEN (see docs/deploy.md).",
      ),
  ),
  Effect.orDie,
);

const SubdomainResponse = Schema.Struct({
  result: Schema.Struct({ subdomain: Schema.String }),
});

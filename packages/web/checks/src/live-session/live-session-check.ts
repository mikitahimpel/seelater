import * as Crypto from "node:crypto";
import * as Https from "node:https";

interface Answer {
  readonly status: number;
  readonly headers: Record<string, string | Array<string> | undefined>;
  readonly body: string;
}

const request = (
  method: string,
  url: string,
  options: { readonly headers?: Record<string, string>; readonly body?: string } = {},
): Promise<Answer> =>
  new Promise((resolve, reject) => {
    const req = Https.request(url, { method, headers: options.headers }, (res) => {
      let body = "";
      res.setEncoding("utf8");
      res.on("data", (chunk: string) => (body += chunk));
      res.on("end", () => resolve({ status: res.statusCode ?? 0, headers: res.headers, body }));
    });
    req.on("error", (error: NodeJS.ErrnoException) =>
      reject(new Error(`request failed: ${error.code ?? "unknown error"}`)),
    );
    req.end(options.body);
  });

const openStream = (
  url: URL,
  headers: Record<string, string>,
): Promise<
  | number
  | {
      readonly messages: Array<string>;
      readonly send: (text: string) => void;
      readonly close: () => void;
    }
> =>
  new Promise((resolve, reject) => {
    const req = Https.request(url, {
      headers: {
        ...headers,
        connection: "Upgrade",
        upgrade: "websocket",
        "sec-websocket-version": "13",
        "sec-websocket-key": Crypto.randomBytes(16).toString("base64"),
      },
    });
    req.on("response", (res) => {
      res.resume();
      resolve(res.statusCode ?? 0);
    });
    req.on("error", (error: NodeJS.ErrnoException) =>
      reject(new Error(`stream failed: ${error.code ?? "unknown error"}`)),
    );
    req.on("upgrade", (_res, socket, head) => {
      const messages: Array<string> = [];
      let buffer = Buffer.from(head);
      const read = () => {
        while (buffer.length >= 2) {
          const opcode = buffer[0]! & 0x0f;
          const length = buffer[1]! & 0x7f;
          if (length > 125 || buffer.length < 2 + length) return;
          if (opcode === 1) messages.push(buffer.toString("utf8", 2, 2 + length));
          buffer = buffer.subarray(2 + length);
        }
      };
      socket.on("data", (chunk: Buffer) => {
        buffer = Buffer.concat([buffer, chunk]);
        read();
      });
      socket.on("error", () => {});
      read();
      resolve({
        messages,
        send: (text) => {
          const payload = Buffer.from(text, "utf8");
          const mask = Crypto.randomBytes(4);
          const masked = Buffer.from(payload.map((byte, i) => byte ^ mask[i % 4]!));
          socket.write(Buffer.concat([Buffer.from([0x81, 0x80 | payload.length]), mask, masked]));
        },
        close: () => socket.destroy(),
      });
    });
    req.end();
  });

const until = async (what: string, done: () => boolean, timeoutMs = 10_000): Promise<void> => {
  const deadline = Date.now() + timeoutMs;
  while (!done()) {
    if (Date.now() > deadline) throw new Error(`FAIL ${what} (timed out)`);
    await new Promise((resolve) => setTimeout(resolve, 100));
  }
};

const required = (name: string): string => {
  const value = process.env[name];
  if (value === undefined || value === "") throw new Error(`${name} is not set`);
  return value;
};

const check = (ok: boolean, message: string) => {
  if (!ok) throw new Error(`FAIL ${message}`);
  console.log(`ok   ${message}`);
};

interface Cookie {
  readonly name: string;
  readonly value: string;
  readonly host: string;
  readonly hostOnly: boolean;
  readonly path: string;
  readonly secure: boolean;
  readonly attributes: ReadonlyArray<string>;
}

const parseSetCookie = (header: string, from: URL): Cookie | "delete" => {
  const [pair = "", ...rest] = header.split(";").map((part) => part.trim());
  const name = pair.slice(0, pair.indexOf("="));
  const attribute = (key: string) =>
    rest.find((a) => a.toLowerCase().startsWith(`${key.toLowerCase()}=`))?.slice(key.length + 1);
  if (attribute("Max-Age") === "0") return "delete";
  const domain = attribute("Domain");
  const path = attribute("Path");
  return {
    name,
    value: pair.slice(name.length + 1),
    host: domain === undefined ? from.hostname : domain.replace(/^\./, ""),
    hostOnly: domain === undefined,
    path: path?.startsWith("/") ? path : from.pathname.replace(/\/[^/]*$/, "") || "/",
    secure: rest.some((a) => a.toLowerCase() === "secure"),
    attributes: rest,
  };
};

const pathMatches = (cookiePath: string, requestPath: string) =>
  requestPath === cookiePath ||
  (requestPath.startsWith(cookiePath) &&
    (cookiePath.endsWith("/") || requestPath[cookiePath.length] === "/"));

const cookieHeader = (jar: ReadonlyArray<Cookie>, to: URL): string =>
  jar
    .filter(
      (c) =>
        (c.hostOnly
          ? to.hostname === c.host
          : to.hostname === c.host || to.hostname.endsWith(`.${c.host}`)) &&
        pathMatches(c.path, to.pathname) &&
        (!c.secure || to.protocol === "https:"),
    )
    .map((c) => `${c.name}=${c.value}`)
    .join("; ");

const d1 = async () => {
  const accountId = required("CLOUDFLARE_ACCOUNT_ID");
  const token = required("CLOUDFLARE_API_TOKEN");
  const name = required("SEELATER_D1_DATABASE");
  const base = `https://api.cloudflare.com/client/v4/accounts/${accountId}/d1/database`;
  const headers = { authorization: `Bearer ${token}`, "content-type": "application/json" };
  const list = await request("GET", `${base}?name=${encodeURIComponent(name)}`, { headers });
  const found = (
    JSON.parse(list.body) as { result?: Array<{ uuid: string; name: string }> }
  ).result?.find((db) => db.name === name);
  if (list.status !== 200 || found === undefined) {
    throw new Error(`D1 database ${name} not found (Cloudflare API answered ${list.status})`);
  }
  return async (sql: string, params: ReadonlyArray<string>) => {
    const answer = await request("POST", `${base}/${found.uuid}/query`, {
      headers,
      body: JSON.stringify({ sql, params }),
    });
    if (answer.status !== 200) throw new Error(`D1 query answered ${answer.status}`);
  };
};

const main = async () => {
  const web = new URL(required("SEELATER_WEB_URL"));
  const at = (path: string) => new URL(path, web);

  const providers = await request("GET", at("/api/auth/providers").href);
  const answered =
    providers.status === 200 ? (JSON.parse(providers.body) as { google?: unknown }) : {};
  check(
    providers.status === 200 && typeof answered.google === "boolean",
    `GET /api/auth/providers on the web origin: ${providers.status} with the providers`,
  );

  const page = await request("GET", web.href);
  const assets = [...page.body.matchAll(/(?:src|href)="(\/assets\/[^"]+)"/g)].map((m) => m[1]!);
  check(assets.length > 0, `the page loads ${assets.length} bundled assets`);
  for (const asset of assets) {
    const file = await request("GET", at(asset).href);
    check(
      file.status === 200 && !file.body.includes("stash-api."),
      `${asset}: no stash-api. origin`,
    );
  }

  const query = await d1();
  const hash = (token: string) => Crypto.createHash("sha256").update(token).digest("hex");
  const tokens = [0, 1].map(() => Crypto.randomBytes(32).toString("base64url"));
  const expiresAt = new Date(Date.now() + 10 * 60 * 1000).toISOString();
  try {
    for (const token of tokens) {
      await query(
        "INSERT INTO sessions (id, user_id, method, expires_at) VALUES (?, 'owner', 'passkey', ?)",
        [hash(token), expiresAt],
      );
    }
    const [first = "", second = ""] = tokens;

    const logoutUrl = at("/api/auth/logout");
    const ended = await request("POST", logoutUrl.href, {
      headers: { cookie: `stash_session=${first}` },
    });
    const setCookie = [ended.headers["set-cookie"] ?? []]
      .flat()
      .find((h) => h.startsWith("stash_session="));
    check(ended.status === 204 && setCookie !== undefined, "/api/auth/logout sets stash_session");
    const attributes = setCookie!.split(";").map((a) => a.trim().toLowerCase());
    for (const expected of ["path=/", "samesite=lax", "secure", "httponly"]) {
      check(attributes.includes(expected), `the cookie carries ${expected}`);
    }
    check(!attributes.some((a) => a.startsWith("domain=")), "the cookie has no Domain (host-only)");

    const stored = parseSetCookie(
      setCookie!
        .replace(/^stash_session=[^;]*/, `stash_session=${second}`)
        .replace(/Max-Age=0/i, "Max-Age=2592000"),
      logoutUrl,
    );
    if (stored === "delete") throw new Error("FAIL the stored cookie would be deleted");
    const jar = [stored];

    const meUrl = at("/api/auth/me");
    const sent = cookieHeader(jar, meUrl);
    check(sent === `stash_session=${second}`, "the jar sends the cookie on /api/auth/me");
    const me = await request("GET", meUrl.href, { headers: { cookie: sent } });
    check(
      me.status === 200 && JSON.parse(me.body).kind === "user",
      `/api/auth/me: ${me.status} user`,
    );
    const account = await request("GET", at("/api/members/me").href, { headers: { cookie: sent } });
    const role = account.status === 200 ? JSON.parse(account.body).role : undefined;
    check(role === "owner", `/api/members/me: ${account.status} ${role}`);
    const people = await request("GET", at("/api/members").href, { headers: { cookie: sent } });
    const owner =
      people.status === 200
        ? (JSON.parse(people.body) as Array<{ role: string; links: number }>).find(
            (member) => member.role === "owner",
          )
        : undefined;
    check(
      owner !== undefined,
      `/api/members: ${people.status}, the owner has ${owner?.links} links`,
    );

    const eventsUrl = at("/api/events");
    check((await openStream(eventsUrl, {})) === 401, "/api/events without a session: 401");
    check(
      (await openStream(eventsUrl, { cookie: sent, origin: "https://other.example.com" })) === 403,
      "/api/events with the session from another origin: 403",
    );
    const stream = await openStream(eventsUrl, { cookie: sent, origin: web.origin });
    if (typeof stream === "number") throw new Error(`FAIL /api/events did not upgrade: ${stream}`);
    try {
      const types = () =>
        stream.messages.flatMap((text) => {
          try {
            return [(JSON.parse(text) as { type?: string }).type];
          } catch {
            return [];
          }
        });
      await until("the stream says stream.ready", () => types().includes("stream.ready"));
      check(true, "/api/events upgrades for the site's own Origin and says stream.ready");
      stream.send("ping");
      await until("the stream answers ping", () => stream.messages.includes("pong"));
      check(true, "the stream answers ping with pong");
    } finally {
      stream.close();
    }

    const out = await request("POST", logoutUrl.href, { headers: { cookie: sent } });
    const after = await request("GET", meUrl.href, { headers: { cookie: sent } });
    check(out.status === 204 && after.status === 401, "logout ends the session: /api/auth/me 401");
  } finally {
    for (const token of tokens) await query("DELETE FROM sessions WHERE id = ?", [hash(token)]);
  }

  const mcpUrl = process.env["SEELATER_MCP_URL"];
  if (mcpUrl !== undefined && mcpUrl !== "") {
    const mcp = new URL(mcpUrl);
    const json = async (path: string) => {
      const answer = await request("GET", new URL(path, mcp).href);
      return answer.status === 200 ? (JSON.parse(answer.body) as Record<string, unknown>) : {};
    };
    const server = await json("/.well-known/oauth-authorization-server");
    check(
      server["issuer"] === mcp.origin &&
        server["authorization_endpoint"] === `${mcp.origin}/authorize` &&
        server["token_endpoint"] === `${mcp.origin}/token` &&
        server["registration_endpoint"] === `${mcp.origin}/register`,
      "the OAuth issuer and endpoints are on the connector URL's host",
    );
    const resource = await json(`/.well-known/oauth-protected-resource${mcp.pathname}`);
    check(
      resource["resource"] === mcp.href &&
        JSON.stringify(resource["authorization_servers"]) === JSON.stringify([mcp.origin]),
      "the protected resource is the connector URL",
    );
    const call = await request("POST", mcp.href, {
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ jsonrpc: "2.0", id: 1, method: "tools/list" }),
    });
    check(
      call.status === 401 &&
        String(call.headers["www-authenticate"]).includes(
          `${mcp.origin}/.well-known/oauth-protected-resource${mcp.pathname}`,
        ),
      `${mcp.pathname} without a token: 401 with the resource metadata of this host`,
    );
  }

  const oldWebUrl = process.env["SEELATER_OLD_WEB_URL"];
  if (oldWebUrl !== undefined && oldWebUrl !== "") {
    const old = new URL(oldWebUrl);
    for (const path of ["/", "/links?q=check"]) {
      const moved = await request("GET", new URL(path, old).href);
      check(
        moved.status === 301 && moved.headers["location"] === at(path).href,
        `GET ${path} on the old host: 301 to the new host`,
      );
    }
    const health = await request("GET", new URL("/api/health", old).href);
    const oldPost = await request("POST", new URL("/api/auth/passkey/options", old).href);
    check(
      health.status === 200 && oldPost.status === 200,
      "the old host still serves the api under /api (GET and POST)",
    );
  }
};

export const run = async (): Promise<void> => {
  try {
    await main();
    console.log("live session check passed");
  } catch (error) {
    console.error(error instanceof Error ? error.message : String(error));
    process.exitCode = 1;
  }
};

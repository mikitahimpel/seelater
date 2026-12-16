import * as OAuthHandler from "./oauth-handler.ts";

export const makeKv = (store: Map<string, string>) => {
  const kv = {
    get: async (key: string, options?: unknown) => {
      const value = store.get(key);
      if (value === undefined) return null;
      const type = typeof options === "string" ? options : (options as { type?: string })?.type;
      return type === "json" ? JSON.parse(value) : value;
    },
    put: async (key: string, value: string) => {
      store.set(key, value);
    },
    delete: async (key: string) => {
      store.delete(key);
    },
    list: async ({ prefix = "" }: { prefix?: string } = {}) => ({
      keys: [...store.keys()].filter((key) => key.startsWith(prefix)).map((name) => ({ name })),
      list_complete: true,
      cacheStatus: null,
    }),
  };
  return kv as unknown as KVNamespace;
};

export type Send = (path: string, init?: RequestInit) => Promise<Response>;

export const clientName = "Synthetic Client";
export const clientRedirectUri = "https://client.example.com/callback";
const clientState = "client-state";
const clientVerifier = "synthetic-client-verifier-0123456789-abcdefghijklmnop";

const base64Url = (bytes: Uint8Array) =>
  btoa(String.fromCharCode(...bytes))
    .replaceAll("+", "-")
    .replaceAll("/", "_")
    .replace(/=+$/, "");

const s256 = async (value: string) =>
  base64Url(new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value))));

const expectStatus = async (step: string, response: Response, status: number) => {
  if (response.status === status) return;
  throw new Error(`${step}: expected ${status}, got ${response.status}: ${await response.text()}`);
};

const location = (response: Response) => new URL(response.headers.get("location")!);

export const cookies = (...responses: ReadonlyArray<Response>) =>
  responses
    .flatMap((response) => response.headers.getSetCookie())
    .map((cookie) => cookie.split(";")[0]!)
    .filter((cookie) => !cookie.endsWith("="))
    .join("; ");

export const grants = (store: Map<string, string>) =>
  [...store.keys()].filter((key) => key.startsWith("grant:"));

export const makeClient = (origin: string, send: Send) => {
  const resource = `${origin}/mcp`;

  const register = async () => {
    const response = await send("/register", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({
        client_name: clientName,
        redirect_uris: [clientRedirectUri],
        token_endpoint_auth_method: "none",
      }),
    });
    await expectStatus("register", response, 201);
    const { client_id } = (await response.json()) as { client_id: string };
    return client_id;
  };

  const consent = async (clientId: string) => {
    const query = new URLSearchParams({
      response_type: "code",
      client_id: clientId,
      redirect_uri: clientRedirectUri,
      state: clientState,
      code_challenge: await s256(clientVerifier),
      code_challenge_method: "S256",
      resource,
    });
    const page = await send(`${OAuthHandler.authorizePath}?${query}`);
    await expectStatus("consent", page, 200);
    const html = await page.text();
    const handle = /name="handle" value="([^"]+)"/.exec(html)?.[1];
    if (handle === undefined) throw new Error("consent: the page has no handle");
    return { page, html, handle };
  };

  const approve = async (clientId: string, decision = "approve") => {
    const { page, handle } = await consent(clientId);
    return send(OAuthHandler.authorizePath, {
      method: "POST",
      headers: { "content-type": "application/x-www-form-urlencoded", cookie: cookies(page) },
      body: new URLSearchParams({ handle, decision }),
    });
  };

  const authorize = async (clientId: string, session: string) => {
    const approved = await approve(clientId);
    await expectStatus("approve", approved, 303);
    const back = location(approved);
    return send(`${back.pathname}${back.search}`, {
      headers: { cookie: `${cookies(approved)}; stash_session=${session}` },
    });
  };

  const exchange = async (clientId: string, code: string) => {
    const response = await send("/token", {
      method: "POST",
      headers: { "content-type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({
        grant_type: "authorization_code",
        code,
        client_id: clientId,
        redirect_uri: clientRedirectUri,
        code_verifier: clientVerifier,
        resource,
      }),
    });
    await expectStatus("token", response, 200);
    const body = (await response.json()) as { access_token: string; token_type: string };
    if (body.token_type.toLowerCase() !== "bearer") throw new Error("token: not a bearer token");
    return body.access_token;
  };

  const issueToken = async (session: string) => {
    const clientId = await register();
    const granted = await authorize(clientId, session);
    await expectStatus("sign-in", granted, 302);
    return exchange(clientId, location(granted).searchParams.get("code")!);
  };

  return { resource, register, consent, approve, authorize, exchange, issueToken };
};

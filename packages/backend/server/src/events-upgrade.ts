import * as LinkEvents from "@seelater/backend-platform/link-events";
import * as Events from "@seelater/contracts-api/events";

const upgradeHeaders = /^(?:upgrade|connection|sec-websocket-.*)$/i;

export const mePath = "/members/me";

export type Namespace = LinkEvents.Namespace<{ fetch(request: Request): Promise<Response> }>;

export const handleEvents = async (
  request: Request,
  api: (request: Request) => Promise<Response>,
  namespace: Namespace | undefined,
  webOrigin: string,
): Promise<Response | undefined> => {
  if (request.method !== "GET" || new URL(request.url).pathname !== Events.path) return undefined;
  if (request.headers.get("upgrade")?.toLowerCase() !== "websocket") return undefined;
  const origin = request.headers.get("origin");
  if (!request.headers.has("authorization") && origin !== null && origin !== webOrigin) {
    return new Response("Forbidden origin", { status: 403 });
  }
  const headers = new Headers(request.headers);
  for (const name of Array.from(headers.keys())) {
    if (upgradeHeaders.test(name)) headers.delete(name);
  }
  const checked = await api(new Request(request.url, { method: "GET", headers }));
  if (checked.status !== 426) return checked;
  if (namespace === undefined) return new Response("Live updates are off", { status: 503 });
  const me = await api(new Request(new URL(mePath, request.url), { method: "GET", headers }));
  if (me.status !== 200) return me;
  const { id } = await me.json<{ id?: unknown }>();
  if (typeof id !== "string" || id === "") {
    return new Response("Live updates are off", { status: 503 });
  }
  return LinkEvents.stub(namespace, id).fetch(request);
};

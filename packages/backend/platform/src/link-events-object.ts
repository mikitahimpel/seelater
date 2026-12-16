import * as LinkEvent from "@seelater/contracts-domain/link-event";
import * as LinkEvents from "./link-events.ts";

export const maxStreams = 32;

export interface State {
  acceptWebSocket(socket: WebSocket): void;
  getWebSockets(): Array<Pick<WebSocket, "send" | "close">>;
  readonly storage?: { deleteAll(): Promise<unknown> };
  setWebSocketAutoResponse(pair?: WebSocketRequestResponsePair): void;
}

export const removedCloseCode = 4001;

export const ready = (now: Date): string =>
  JSON.stringify({ type: "stream.ready", at: now.toISOString() } satisfies Record<
    keyof LinkEvent.StreamReady,
    string
  >);

export const broadcast = (
  sockets: ReadonlyArray<Pick<WebSocket, "send">>,
  text: string,
): number => {
  let sent = 0;
  for (const socket of sockets) {
    try {
      socket.send(text);
      sent++;
    } catch {}
  }
  return sent;
};

export const broadcastAll = (
  sockets: ReadonlyArray<Pick<WebSocket, "send">>,
  body: string,
): number => {
  let sent = 0;
  for (const text of body.split("\n")) if (text !== "") sent = broadcast(sockets, text);
  return sent;
};

export class LinkEventsObject {
  constructor(private readonly state: State) {
    state.setWebSocketAutoResponse(
      new WebSocketRequestResponsePair(LinkEvent.ping, LinkEvent.pong),
    );
  }

  async fetch(request: Request): Promise<Response> {
    const url = new URL(request.url);
    if (request.method === "POST" && url.pathname === LinkEvents.publishPath) {
      const sent = broadcastAll(this.state.getWebSockets(), await request.text());
      return Response.json({ sent });
    }
    if (request.method === "POST" && url.pathname === LinkEvents.closePath) {
      const sockets = this.state.getWebSockets();
      for (const socket of sockets) {
        try {
          socket.close(removedCloseCode, "The account was removed");
        } catch {}
      }
      await this.state.storage?.deleteAll();
      return Response.json({ closed: sockets.length });
    }
    if (request.headers.get("upgrade")?.toLowerCase() !== "websocket") {
      return new Response("Expected a WebSocket", { status: 426 });
    }
    if (this.state.getWebSockets().length >= maxStreams) {
      return new Response("Too many open streams", { status: 503 });
    }
    const pair = new WebSocketPair();
    this.state.acceptWebSocket(pair[1]);
    pair[1].send(ready(new Date()));
    return new Response(null, { status: 101, webSocket: pair[0] });
  }

  webSocketClose(socket: Pick<WebSocket, "close">): void {
    try {
      socket.close(1000);
    } catch {}
  }
}

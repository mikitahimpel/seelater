import * as Cause from "effect/Cause";
import * as Context from "effect/Context";
import * as Data from "effect/Data";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Queue from "effect/Queue";
import * as Stream from "effect/Stream";

export class LiveSocketError extends Data.TaggedError("LiveSocketError")<{
  readonly reason: "closed" | "error" | "silent";
}> {}

export interface KeepAlive {
  readonly ping: string;
  readonly pong: string;
  readonly everyMillis: number;
  readonly timeoutMillis: number;
}

export class LiveSocket extends Context.Service<
  LiveSocket,
  {
    readonly messages: (
      url: string,
      options?: { readonly keepAlive?: KeepAlive },
    ) => Stream.Stream<string, LiveSocketError>;
  }
>()("@seelater/web-platform/LiveSocket") {}

export const socketUrl = (url: string, base: string): string => {
  const target = new URL(url, base);
  target.protocol = target.protocol === "https:" ? "wss:" : "ws:";
  return target.href;
};

export const layer: Layer.Layer<LiveSocket> = Layer.succeed(LiveSocket)({
  messages: (url, options) =>
    Stream.callback<string, LiveSocketError>((queue) =>
      Effect.acquireRelease(
        Effect.sync(() => {
          const keepAlive = options?.keepAlive;
          let pingTimer: ReturnType<typeof setInterval> | undefined;
          let pongTimer: ReturnType<typeof setTimeout> | undefined;
          const stop = () => {
            clearInterval(pingTimer);
            clearTimeout(pongTimer);
          };
          const fail = (reason: LiveSocketError["reason"]) => {
            stop();
            Queue.failCauseUnsafe(queue, Cause.fail(new LiveSocketError({ reason })));
          };
          let socket: WebSocket;
          try {
            socket = new WebSocket(socketUrl(url, window.location.href));
          } catch {
            fail("error");
            return () => {};
          }
          socket.addEventListener("open", () => {
            if (keepAlive === undefined) return;
            pingTimer = setInterval(() => {
              if (socket.readyState !== WebSocket.OPEN) return;
              socket.send(keepAlive.ping);
              pongTimer ??= setTimeout(() => fail("silent"), keepAlive.timeoutMillis);
            }, keepAlive.everyMillis);
          });
          socket.addEventListener("message", (event) => {
            if (typeof event.data !== "string") return;
            if (keepAlive !== undefined && event.data === keepAlive.pong) {
              clearTimeout(pongTimer);
              pongTimer = undefined;
              return;
            }
            Queue.offerUnsafe(queue, event.data);
          });
          socket.addEventListener("error", () => fail("error"));
          socket.addEventListener("close", () => fail("closed"));
          return () => {
            stop();
            socket.close();
          };
        }),
        (close) => Effect.sync(close),
      ),
    ),
});

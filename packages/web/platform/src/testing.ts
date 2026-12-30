import * as Clipboard from "@effect/platform-browser/Clipboard";
import * as Cause from "effect/Cause";
import * as IndexedDb from "@effect/platform-browser/IndexedDb";
import * as Permissions from "@effect/platform-browser/Permissions";
import * as Context from "effect/Context";
import * as Effect from "effect/Effect";
import * as HttpClient from "effect/http/HttpClient";
import type * as HttpClientRequest from "effect/http/HttpClientRequest";
import * as HttpClientResponse from "effect/http/HttpClientResponse";
import * as Layer from "effect/Layer";
import * as KeyValueStore from "effect/persistence/KeyValueStore";
import * as PubSub from "effect/PubSub";
import * as Queue from "effect/Queue";
import * as Ref from "effect/Ref";
import * as Stream from "effect/Stream";
import * as SubscriptionRef from "effect/SubscriptionRef";
import { IDBFactory, IDBKeyRange } from "fake-indexeddb";
import type * as Live from "./live.ts";
import { Keyboard, type KeyPress } from "./keyboard.ts";
import * as Locale from "./locale.ts";
import { LiveSocket, LiveSocketError } from "./live-socket.ts";
import { Network } from "./network.ts";
import { PasskeyError, Passkeys, type Json, type PasskeyErrorReason } from "./passkeys.ts";
import * as Dismissals from "./dismissals.ts";
import * as RecentSearches from "./recent-searches.ts";
import { Share, ShareError, type ShareData } from "./share.ts";
import * as Theme from "./theme.ts";
import { Visibility, type VisibilityState } from "./visibility.ts";

export const layerKeyValueStore: Layer.Layer<KeyValueStore.KeyValueStore> =
  KeyValueStore.layerMemory;

export const layerIndexedDb: Layer.Layer<IndexedDb.IndexedDb> = Layer.sync(IndexedDb.IndexedDb)(
  () => IndexedDb.make({ indexedDB: new IDBFactory(), IDBKeyRange }),
);

export const layerClipboard: Layer.Layer<Clipboard.Clipboard> = Layer.effect(Clipboard.Clipboard)(
  Effect.gen(function* () {
    const state = yield* Ref.make<{ readonly text: string; readonly items: ClipboardItems }>({
      text: "",
      items: [],
    });
    const write = (items: ClipboardItems) => Ref.set(state, { text: "", items });
    return {
      ...Clipboard.make({
        read: Effect.map(Ref.get(state), ({ items }) => items),
        readString: Effect.map(Ref.get(state), ({ text }) => text),
        write,
        writeString: (text) => Ref.set(state, { text, items: [] }),
      }),
      writeBlob: (blob: Blob) =>
        write([
          { presentationStyle: "unspecified", types: [blob.type], getType: async () => blob },
        ]),
    };
  }),
);

const PermissionsTypeId = "~@effect/platform-browser/Permissions";

export const layerPermissions = (
  states: Partial<Record<PermissionName, PermissionState>> = {},
): Layer.Layer<Permissions.Permissions> =>
  Layer.succeed(Permissions.Permissions)({
    [PermissionsTypeId]: PermissionsTypeId,
    query: (name) =>
      Effect.sync(() =>
        Object.assign(new EventTarget(), {
          name,
          state: states[name] ?? ("prompt" as const),
          onchange: null,
        }),
      ),
  });

export const layerHttpClient = (
  handler: (request: HttpClientRequest.HttpClientRequest) => Effect.Effect<Response> = () =>
    Effect.succeed(new Response(null, { status: 404 })),
): Layer.Layer<HttpClient.HttpClient> =>
  Layer.succeed(HttpClient.HttpClient)(
    HttpClient.make((request) =>
      Effect.map(handler(request), (response) => HttpClientResponse.fromWeb(request, response)),
    ),
  );

export class TestShare extends Context.Service<
  TestShare,
  {
    readonly shared: Effect.Effect<ReadonlyArray<ShareData>>;
  }
>()("@seelater/web-platform/TestShare") {}

export const layerShare = (
  options: { readonly supported?: boolean } = {},
): Layer.Layer<Share | TestShare> =>
  Layer.effectContext(
    Effect.gen(function* () {
      const supported = options.supported ?? true;
      const shared = yield* Ref.make<ReadonlyArray<ShareData>>([]);
      return Context.make(Share, {
        canShare: () => Effect.succeed(supported),
        share: (data) =>
          supported
            ? Ref.update(shared, (all) => [...all, data])
            : Effect.fail(new ShareError({ reason: "Unsupported" })),
      }).pipe(Context.add(TestShare, { shared: Ref.get(shared) }));
    }),
  );

export class TestNetwork extends Context.Service<
  TestNetwork,
  { readonly setOnline: (online: boolean) => Effect.Effect<void> }
>()("@seelater/web-platform/TestNetwork") {}

export const layerNetwork = (
  options: { readonly online?: boolean } = {},
): Layer.Layer<Network | TestNetwork> =>
  Layer.effectContext(
    Effect.gen(function* () {
      const online = yield* SubscriptionRef.make(options.online ?? true);
      return Context.make(Network, {
        isOnline: SubscriptionRef.get(online),
        changes: SubscriptionRef.changes(online).pipe(Stream.changes),
      }).pipe(
        Context.add(TestNetwork, { setOnline: (value) => SubscriptionRef.set(online, value) }),
      );
    }),
  );

export class TestVisibility extends Context.Service<
  TestVisibility,
  {
    readonly setState: (state: VisibilityState) => Effect.Effect<void>;
    readonly focus: Effect.Effect<void>;
  }
>()("@seelater/web-platform/TestVisibility") {}

export const layerVisibility = (
  options: { readonly state?: VisibilityState } = {},
): Layer.Layer<Visibility | TestVisibility> =>
  Layer.effectContext(
    Effect.gen(function* () {
      const state = yield* SubscriptionRef.make(options.state ?? "visible");
      const focuses = yield* PubSub.unbounded<void>();
      return Context.make(Visibility, {
        current: SubscriptionRef.get(state),
        changes: SubscriptionRef.changes(state).pipe(Stream.changes),
        focused: Stream.fromPubSub(focuses),
      }).pipe(
        Context.add(TestVisibility, {
          setState: (value) => SubscriptionRef.set(state, value),
          focus: Effect.asVoid(PubSub.publish(focuses, undefined)),
        }),
      );
    }),
  );

export class TestLiveSocket extends Context.Service<
  TestLiveSocket,
  {
    readonly opened: Effect.Effect<ReadonlyArray<string>>;
    readonly open: Effect.Effect<number>;
    readonly send: (message: string) => Effect.Effect<void>;
    readonly drop: (reason?: LiveSocketError["reason"]) => Effect.Effect<void>;
    readonly setReachable: (reachable: boolean) => Effect.Effect<void>;
  }
>()("@seelater/web-platform/TestLiveSocket") {}

export const layerLiveSocket = (
  options: { readonly reachable?: boolean } = {},
): Layer.Layer<LiveSocket | TestLiveSocket> =>
  Layer.effectContext(
    Effect.sync(() => {
      let reachable = options.reachable ?? true;
      const opened: Array<string> = [];
      const connections = new Set<Queue.Enqueue<string, LiveSocketError>>();
      return Context.make(LiveSocket, {
        messages: (url) =>
          Stream.callback<string, LiveSocketError>((queue) =>
            Effect.acquireRelease(
              Effect.sync(() => {
                opened.push(url);
                if (reachable) connections.add(queue);
                else
                  Queue.failCauseUnsafe(
                    queue,
                    Cause.fail(new LiveSocketError({ reason: "error" })),
                  );
              }),
              () => Effect.sync(() => void connections.delete(queue)),
            ),
          ),
      }).pipe(
        Context.add(TestLiveSocket, {
          opened: Effect.sync(() => [...opened]),
          open: Effect.sync(() => connections.size),
          send: (message) =>
            Effect.sync(() => {
              for (const queue of connections) Queue.offerUnsafe(queue, message);
            }),
          drop: (reason = "closed") =>
            Effect.sync(() => {
              for (const queue of connections) {
                connections.delete(queue);
                Queue.failCauseUnsafe(queue, Cause.fail(new LiveSocketError({ reason })));
              }
            }),
          setReachable: (value) => Effect.sync(() => void (reachable = value)),
        }),
      );
    }),
  );

export class TestTheme extends Context.Service<
  TestTheme,
  {
    readonly setSystemScheme: (scheme: Theme.Scheme) => Effect.Effect<void>;
    readonly isDark: Effect.Effect<boolean>;
  }
>()("@seelater/web-platform/TestTheme") {}

export const layerTheme = (
  options: { readonly system?: Theme.Scheme } = {},
): Layer.Layer<Theme.Theme | TestTheme, never, KeyValueStore.KeyValueStore> =>
  Layer.effectContext(
    Effect.gen(function* () {
      const system = yield* SubscriptionRef.make<Theme.Scheme>(options.system ?? "light");
      const dark = yield* Ref.make(false);
      const theme = yield* Theme.make({
        systemScheme: SubscriptionRef.get(system),
        systemChanges: SubscriptionRef.changes(system).pipe(Stream.drop(1)),
        apply: (scheme) => Ref.set(dark, scheme === "dark"),
      });
      return Context.make(Theme.Theme, theme).pipe(
        Context.add(TestTheme, {
          setSystemScheme: (scheme) => SubscriptionRef.set(system, scheme),
          isDark: Ref.get(dark),
        }),
      );
    }),
  );

export class TestLocale extends Context.Service<
  TestLocale,
  {
    readonly applied: Effect.Effect<string | undefined>;
    readonly described: Effect.Effect<Locale.Head | undefined>;
  }
>()("@seelater/web-platform/TestLocale") {}

export const layerLocale = (
  options: { readonly languages?: ReadonlyArray<string> } = {},
): Layer.Layer<Locale.Locale | TestLocale, never, KeyValueStore.KeyValueStore> =>
  Layer.effectContext(
    Effect.gen(function* () {
      const applied = yield* Ref.make<string | undefined>(undefined);
      const described = yield* Ref.make<Locale.Head | undefined>(undefined);
      const locale = yield* Locale.make({
        languages: Effect.succeed(options.languages ?? ["en-US"]),
        apply: (language) => Ref.set(applied, language),
        describe: (head) => Ref.set(described, head),
      });
      return Context.make(Locale.Locale, locale).pipe(
        Context.add(TestLocale, { applied: Ref.get(applied), described: Ref.get(described) }),
      );
    }),
  );

export class TestKeyboard extends Context.Service<
  TestKeyboard,
  {
    readonly press: (press: Partial<KeyPress> & Pick<KeyPress, "key">) => Effect.Effect<boolean>;
    readonly focused: Effect.Effect<ReadonlyArray<string>>;
  }
>()("@seelater/web-platform/TestKeyboard") {}

export const layerKeyboard: Layer.Layer<Keyboard | TestKeyboard> = Layer.effectContext(
  Effect.gen(function* () {
    const listeners = new Set<(press: KeyPress) => boolean>();
    const focused = yield* Ref.make<ReadonlyArray<string>>([]);
    return Context.make(Keyboard, {
      presses: (match) =>
        Stream.callback<KeyPress>((queue) => {
          const listener = (press: KeyPress) => match(press) && Queue.offerUnsafe(queue, press);
          return Effect.acquireRelease(
            Effect.sync(() => listeners.add(listener)),
            () => Effect.sync(() => listeners.delete(listener)),
          );
        }),
      focus: (selector) => Ref.update(focused, (all) => [...all, selector]).pipe(Effect.as(true)),
    }).pipe(
      Context.add(TestKeyboard, {
        press: (press) =>
          Effect.sync(() => {
            const full: KeyPress = {
              metaKey: false,
              ctrlKey: false,
              altKey: false,
              shiftKey: false,
              typing: false,
              control: false,
              handled: false,
              modal: false,
              ...press,
            };
            return [...listeners].map((listener) => listener(full)).includes(true);
          }),
        focused: Ref.get(focused),
      }),
    );
  }),
);

export const layerRecentSearches: Layer.Layer<RecentSearches.RecentSearches> =
  RecentSearches.layer.pipe(Layer.provide(layerKeyValueStore));

export const layerDismissals: Layer.Layer<Dismissals.Dismissals> = Dismissals.layer.pipe(
  Layer.provide(layerKeyValueStore),
);

export const layerPasskeys = (authenticator?: {
  readonly create: (options: Json) => Promise<Json | PasskeyErrorReason>;
  readonly get: (options: Json) => Promise<Json | PasskeyErrorReason>;
}): Layer.Layer<Passkeys> => {
  const run = (answer: (options: Json) => Promise<Json | PasskeyErrorReason>, options: Json) =>
    Effect.promise(() => answer(options)).pipe(
      Effect.flatMap((result) =>
        typeof result === "string"
          ? Effect.fail(new PasskeyError({ reason: result }))
          : Effect.succeed(result),
      ),
    );
  return Layer.succeed(Passkeys)({
    supported: Effect.succeed(authenticator !== undefined),
    create: (options) =>
      authenticator === undefined
        ? Effect.fail(new PasskeyError({ reason: "Unsupported" }))
        : run(authenticator.create, options),
    get: (options) =>
      authenticator === undefined
        ? Effect.fail(new PasskeyError({ reason: "Unsupported" }))
        : run(authenticator.get, options),
  });
};

export const layer: Layer.Layer<
  | Live.Services
  | TestShare
  | TestNetwork
  | TestVisibility
  | TestTheme
  | TestLocale
  | TestKeyboard
  | TestLiveSocket
> = Layer.mergeAll(
  Layer.mergeAll(layerTheme(), layerLocale(), RecentSearches.layer, Dismissals.layer).pipe(
    Layer.provideMerge(layerKeyValueStore),
  ),
  layerIndexedDb,
  layerClipboard,
  layerPermissions(),
  layerHttpClient(),
  layerShare(),
  layerNetwork(),
  layerVisibility(),
  layerKeyboard,
  layerLiveSocket(),
);

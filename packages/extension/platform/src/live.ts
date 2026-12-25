import * as FetchHttpClient from "effect/http/FetchHttpClient";
import type * as HttpClient from "effect/http/HttpClient";
import * as Layer from "effect/Layer";
import * as BrowserIdentity from "./browser-identity.ts";
import * as ExtensionConfig from "./extension-config.ts";
import * as ExtensionPages from "./extension-pages.ts";
import * as HostApp from "./host-app.ts";
import * as SeeLaterApiClient from "./seelater-api-client.ts";
import * as ToolbarAction from "./browser-action.ts";
import * as Alarms from "./browser-alarms.ts";
import * as Clipboard from "./browser-clipboard.ts";
import * as Commands from "./browser-commands.ts";
import * as Spaces from "./browser-spaces.ts";
import * as Storage from "./browser-storage.ts";
import * as Tabs from "./browser-tabs.ts";
import * as Windows from "./browser-windows.ts";
import * as Workspaces from "./browser-workspaces.ts";

export type Services =
  | Tabs.Tabs
  | Windows.Windows
  | Storage.Storage
  | Alarms.Alarms
  | Commands.Commands
  | Clipboard.Clipboard
  | Workspaces.Workspaces
  | Spaces.TabGroups
  | Spaces.Containers
  | Spaces.SpaceOf
  | Spaces.OpenInSpace
  | ToolbarAction.ToolbarAction
  | ExtensionPages.ExtensionPages
  | BrowserIdentity.BrowserIdentity
  | HttpClient.HttpClient
  | ExtensionConfig.ExtensionConfig
  | SeeLaterApiClient.SeeLaterApiClient;

export const layerHttpClient: Layer.Layer<HttpClient.HttpClient> = FetchHttpClient.layer;

const browserLayer = Layer.mergeAll(
  Tabs.layer,
  Windows.layer,
  Storage.layer,
  Alarms.layer,
  Commands.layer,
  Clipboard.layer,
  Workspaces.layer,
  Spaces.layerTabGroups,
  Spaces.layerContainers,
  ToolbarAction.layer,
  ExtensionPages.layer,
  BrowserIdentity.layer,
  layerHttpClient,
);

export const layer: Layer.Layer<Services> = SeeLaterApiClient.layer.pipe(
  Layer.provideMerge(ExtensionConfig.layer),
  Layer.provideMerge(Layer.mergeAll(Spaces.layer, Spaces.layerOpenInSpace)),
  Layer.provideMerge(browserLayer),
);

export const layerSafari: Layer.Layer<Services> = SeeLaterApiClient.layer.pipe(
  Layer.provideMerge(ExtensionConfig.layerHostApp.pipe(Layer.provide(HostApp.layer))),
  Layer.provideMerge(Layer.mergeAll(Spaces.layer, Spaces.layerOpenInSpace)),
  Layer.provideMerge(browserLayer),
);

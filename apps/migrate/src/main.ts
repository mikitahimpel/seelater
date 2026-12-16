import { NodeHttpClient, NodeRuntime, NodeServices } from "@effect/platform-node";
import { Effect, Layer } from "effect";
import { Command } from "effect/cli";
import * as ImportCommand from "@stash/migrate-importer/import-command";
import * as StashApiClient from "@stash/migrate-importer/stash-api-client";

const apiClient = StashApiClient.layerConfig.pipe(Layer.provide(NodeHttpClient.layerUndici));

Command.run(ImportCommand.make(apiClient), { version: "0.0.0" }).pipe(
  Effect.provide(NodeServices.layer),
  NodeRuntime.runMain,
);

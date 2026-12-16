import { NodeHttpClient, NodeRuntime, NodeServices } from "@effect/platform-node";
import { Effect, Layer } from "effect";
import { Command } from "effect/cli";
import * as ImportCommand from "@seelater/migrate-importer/import-command";
import * as SeeLaterApiClient from "@seelater/migrate-importer/seelater-api-client";

const apiClient = SeeLaterApiClient.layerConfig.pipe(Layer.provide(NodeHttpClient.layerUndici));

Command.run(ImportCommand.make(apiClient), { version: "0.0.0" }).pipe(
  Effect.provide(NodeServices.layer),
  NodeRuntime.runMain,
);

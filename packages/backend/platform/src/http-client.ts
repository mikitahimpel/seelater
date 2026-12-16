import * as FetchHttpClient from "effect/http/FetchHttpClient";
import type * as HttpClient from "effect/http/HttpClient";
import type * as Layer from "effect/Layer";

export const layer: Layer.Layer<HttpClient.HttpClient> = FetchHttpClient.layer;

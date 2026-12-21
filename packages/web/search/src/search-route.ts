import type * as SearchGroup from "@seelater/contracts-api/search";
import * as Link from "@seelater/contracts-domain/link";
import * as Schema from "effect/Schema";
import * as SearchRequest from "./search-request.ts";

export type Query = Readonly<Record<string, string | null | ReadonlyArray<string | null>>>;

export interface State {
  readonly q: string;
  readonly status: Link.LinkStatus | "";
  readonly mode: SearchGroup.SearchMode;
  readonly device: string;
  readonly range: SearchRequest.Range | "";
}

export const empty: State = {
  q: SearchRequest.emptyForm.q,
  status: SearchRequest.emptyForm.status,
  mode: SearchRequest.emptyForm.mode,
  device: SearchRequest.emptyForm.device,
  range: SearchRequest.emptyForm.range,
};

const first = (value: Query[string] | undefined): string => {
  const raw = typeof value === "string" || value == null ? value : value[0];
  return raw ?? "";
};

const isStatus = Schema.is(Link.LinkStatus);
const isMode = (value: string): value is SearchGroup.SearchMode =>
  SearchRequest.modes.some((mode) => mode.value === value);
const isRange = (value: string): value is SearchRequest.Range =>
  SearchRequest.ranges.some((range) => range.value === value);

export const fromQuery = (query: Query): State => {
  const mode = first(query["mode"]);
  const range = first(query["range"]);
  const status = first(query["status"]);
  return {
    q: first(query["q"]),
    status: isStatus(status) ? status : empty.status,
    mode: isMode(mode) ? mode : empty.mode,
    device: first(query["device"]),
    range: isRange(range) ? range : empty.range,
  };
};

const own: ReadonlySet<string> = new Set(["q", "status", "mode", "device", "range"]);

export const searching = (state: State): boolean => state.q.trim() !== "";

export const withState = <V extends Query[string]>(
  query: Readonly<Record<string, V>>,
  state: State,
): Record<string, V | string> => {
  const rest: Record<string, V | string> = Object.fromEntries(
    Object.entries(query).filter(([key]) => !own.has(key)),
  );
  if (!searching(state)) return rest;
  return {
    ...rest,
    q: state.q,
    ...(state.status === "" ? {} : { status: state.status }),
    ...(state.mode === empty.mode ? {} : { mode: state.mode }),
    ...(state.device === "" ? {} : { device: state.device }),
    ...(state.range === "" ? {} : { range: state.range }),
  };
};

export const withQ = <V extends Query[string]>(
  query: Readonly<Record<string, V>>,
  q: string,
): Record<string, V | string> => withState(query, { ...fromQuery(query), q });

import type * as SearchGroup from "@seelater/contracts-api/search";
import * as Device from "@seelater/contracts-domain/device";
import * as Link from "@seelater/contracts-domain/link";
import * as Space from "@seelater/contracts-domain/space";
import * as Tag from "@seelater/contracts-domain/tag";
import type * as Catalogs from "@seelater/web-i18n/catalogs";
import * as DateTime from "effect/DateTime";
import * as Schema from "effect/Schema";

export type Range = "week" | "month" | "year";

export interface Form {
  readonly q: string;
  readonly status: Link.LinkStatus | "";
  readonly mode: SearchGroup.SearchMode;
  readonly type: Link.LinkType | "";
  readonly device: string;
  readonly range: Range | "";
  readonly tag: string;
  readonly space: string;
}

export const emptyForm: Form = {
  q: "",
  status: "",
  mode: "hybrid",
  type: "",
  device: "",
  range: "",
  tag: "",
  space: "",
};

export const modes: ReadonlyArray<{
  readonly value: SearchGroup.SearchMode;
  readonly label: Catalogs.MessageKey;
}> = [
  { value: "hybrid", label: "search.mode.hybrid" },
  { value: "semantic", label: "search.mode.semantic" },
  { value: "keyword", label: "search.mode.keyword" },
];

export const matchesWords = (mode: SearchGroup.SearchMode): boolean => mode !== "semantic";

export const types: ReadonlyArray<Link.LinkType> = Link.LinkType.literals;

export const typeLabels: Readonly<Record<Link.LinkType, Catalogs.MessageKey>> = {
  article: "search.type.article",
  video: "search.type.video",
  tool: "search.type.tool",
  repo: "search.type.repo",
  other: "search.type.other",
};

export const ranges: ReadonlyArray<{
  readonly value: Range;
  readonly label: Catalogs.MessageKey;
}> = [
  { value: "week", label: "search.range.week" },
  { value: "month", label: "search.range.month" },
  { value: "year", label: "search.range.year" },
];

const rangeDays: Readonly<Record<Range, number>> = { week: 7, month: 30, year: 365 };

const hour = 60 * 60 * 1000;

export const since = (range: Range, now: DateTime.Utc): DateTime.Utc =>
  DateTime.subtract(DateTime.makeUnsafe(Math.floor(DateTime.toEpochMillis(now) / hour) * hour), {
    days: rangeDays[range],
  });

const maxQueryLength = 500;
const isTagName = Schema.is(Tag.TagName);
const isSpaceName = Schema.is(Space.SpaceName);
const isLinkType = Schema.is(Link.LinkType);
const isStatus = Schema.is(Link.LinkStatus);
const isDeviceId = Schema.is(Device.DeviceId);
const isRange = (value: string): value is Range => value in rangeDays;

export const filters = (
  form: Form,
  now: DateTime.Utc,
): Pick<SearchGroup.SearchQuery, "type" | "status" | "tag" | "space" | "deviceId" | "since"> => {
  const tag = form.tag.trim().toLowerCase();
  const space = form.space.trim();
  return {
    ...(isLinkType(form.type) ? { type: form.type } : {}),
    ...(isStatus(form.status) ? { status: form.status } : {}),
    ...(isTagName(tag) ? { tag } : {}),
    ...(isSpaceName(space) ? { space } : {}),
    ...(isDeviceId(form.device) ? { deviceId: form.device } : {}),
    ...(isRange(form.range) ? { since: since(form.range, now) } : {}),
  };
};

export const fromForm = (form: Form, now: DateTime.Utc): SearchGroup.SearchQuery | undefined => {
  const q = form.q.trim().slice(0, maxQueryLength);
  if (q === "") return undefined;
  return { q, mode: form.mode, ...filters(form, now) };
};

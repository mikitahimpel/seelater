import type * as Link from "@seelater/contracts-domain/link";
import type * as Catalogs from "@seelater/web-i18n/catalogs";
import type * as Translator from "@seelater/web-i18n/translator";

export const maxPicks = 3;

export const orderPicks = (
  ids: ReadonlyArray<Link.LinkId>,
  links: ReadonlyArray<Link.Link>,
): ReadonlyArray<Link.Link> =>
  ids.flatMap((id) => {
    const found = links.find((link) => link.id === id);
    return found === undefined ? [] : [found];
  });

export const readCount = (picks: ReadonlyArray<Link.Link>): number =>
  picks.filter((link) => link.status !== "new").length;

export const progress = (
  picks: ReadonlyArray<Link.Link>,
  translator: Translator.Translator,
): string => translator.t("links.today.progress", { read: readCount(picks), total: picks.length });

export const allRead = (picks: ReadonlyArray<Link.Link>): boolean =>
  picks.length > 0 && readCount(picks) === picks.length;

const greetings = {
  morning: ["links.today.morning", "links.today.morningNamed"],
  afternoon: ["links.today.afternoon", "links.today.afternoonNamed"],
  evening: ["links.today.evening", "links.today.eveningNamed"],
} as const satisfies Record<string, readonly [Catalogs.MessageKey, Catalogs.MessageKey]>;

const partOfDay = (hour: number): keyof typeof greetings =>
  hour < 5 ? "evening" : hour < 12 ? "morning" : hour < 18 ? "afternoon" : "evening";

export const greeting = (
  hour: number,
  name: string | undefined,
  translator: Translator.Translator,
): string => {
  const [plain, named] = greetings[partOfDay(hour)];
  const first = name?.trim().split(/\s+/)[0] ?? "";
  return first === "" ? translator.t(plain) : translator.t(named, { name: first });
};

import * as LinkEvents from "@seelater/backend-platform/link-events";
import * as Security from "@seelater/contracts-api/security";
import type * as Link from "@seelater/contracts-domain/link";
import * as DateTime from "effect/DateTime";
import * as Effect from "effect/Effect";
import * as Option from "effect/Option";
import * as LinksRepo from "./links-repo.ts";

export const updated = (
  link: Link.Link,
): Effect.Effect<void, never, LinkEvents.LinkEvents | Security.CurrentUser> =>
  Effect.gen(function* () {
    const events = yield* LinkEvents.LinkEvents;
    const user = yield* Security.CurrentUser;
    yield* events.publish(user.id, { type: "link.updated", at: yield* DateTime.now, link });
  });

export const maxSavedEvents = 100;

export const saved = (
  links: ReadonlyArray<Link.Link>,
): Effect.Effect<void, never, LinkEvents.LinkEvents | Security.CurrentUser> =>
  Effect.gen(function* () {
    if (links.length === 0) return;
    const events = yield* LinkEvents.LinkEvents;
    const user = yield* Security.CurrentUser;
    const at = yield* DateTime.now;
    yield* events.publishAll(
      user.id,
      links.slice(0, maxSavedEvents).map((link) => ({ type: "link.updated" as const, at, link })),
    );
  });

export const deleted = (
  id: Link.LinkId,
): Effect.Effect<void, never, LinkEvents.LinkEvents | Security.CurrentUser> =>
  Effect.gen(function* () {
    const events = yield* LinkEvents.LinkEvents;
    const user = yield* Security.CurrentUser;
    yield* events.publish(user.id, { type: "link.deleted", at: yield* DateTime.now, id });
  });

export const changed = (
  id: Link.LinkId,
): Effect.Effect<void, never, LinkEvents.LinkEvents | LinksRepo.LinksRepo | Security.CurrentUser> =>
  Effect.gen(function* () {
    const repo = yield* LinksRepo.LinksRepo;
    const link = yield* repo.findById(id);
    if (Option.isSome(link)) yield* updated(link.value);
  }).pipe(
    Effect.catchCause((cause) =>
      Effect.logWarning(`link events: ${id} was not read for its update`, cause),
    ),
  );

import * as AuthHandlers from "@seelater/backend-auth/auth-handlers";
import * as DigestHandlers from "@seelater/backend-digest/digest-handlers";
import * as EventsHandlers from "@seelater/backend-links/events-handlers";
import * as LinksHandlers from "@seelater/backend-links/links-handlers";
import * as ConnectHandlers from "@seelater/backend-auth/connect-handlers";
import * as PairingsHandlers from "@seelater/backend-auth/pairings-handlers";
import * as SignInHandlers from "@seelater/backend-auth/sign-in-handlers";
import * as TokensHandlers from "@seelater/backend-auth/tokens-handlers";
import * as SearchHandlers from "@seelater/backend-search/search-handlers";
import * as InvitesHandlers from "@seelater/backend-users/invites-handlers";
import * as MembersHandlers from "@seelater/backend-users/members-handlers";
import * as DevicesHandlers from "@seelater/backend-tabs/devices-handlers";
import * as TabsHandlers from "@seelater/backend-tabs/tabs-handlers";
import * as Layer from "effect/Layer";

export const layer = Layer.mergeAll(
  LinksHandlers.layer,
  SearchHandlers.layer,
  TabsHandlers.layer,
  DevicesHandlers.layer,
  TokensHandlers.layer,
  AuthHandlers.layer,
  DigestHandlers.layer,
  PairingsHandlers.layer,
  ConnectHandlers.layer,
  EventsHandlers.layer,
  MembersHandlers.layer,
  InvitesHandlers.layer,
  SignInHandlers.layer,
);

import {
  AuthorizationError,
  CimdFetchError,
  authorizationErrorRedirect,
  type AuthRequest,
  type OAuthHelpers,
} from "@cloudflare/workers-oauth-provider";
import * as Security from "@seelater/contracts-api/security";
import * as Pages from "./authorize-pages.ts";

export const authorizePath = "/authorize";
export const sessionPath = "/authorize/session";

export const loginPath = "/login";

export interface Props {
  readonly userId: string;
  readonly apiToken: string;
}

export interface Options {
  readonly origin: string;
  readonly webSignIn?: {
    readonly mintForSession: (session: string) => Promise<{
      readonly token: string;
      readonly userId: string;
      readonly revoke: () => Promise<void>;
    } | null>;
  };
}

const cookieOf = (request: Request, name: string): string | undefined => {
  for (const part of (request.headers.get("cookie") ?? "").split(";")) {
    const at = part.indexOf("=");
    if (at > 0 && part.slice(0, at).trim() === name) return part.slice(at + 1).trim();
  }
  return undefined;
};

const html = (body: string, headers = new Headers(), status = 200) => {
  headers.set("content-type", "text/html; charset=utf-8");
  return new Response(body, { status, headers });
};

const text = (message: string, status: number) =>
  new Response(message, { status, headers: { "content-type": "text/plain; charset=utf-8" } });

const redirect = (location: string, headers = new Headers(), status = 302) => {
  headers.set("location", location);
  return new Response(null, { status, headers });
};

export const make = (options: Options) => {
  const showConsent = async (request: Request, oauth: OAuthHelpers) => {
    const authRequest = await oauth.parseAuthRequest(request);
    const details = await oauth.describeConsent(authRequest);
    const consent = await oauth.beginConsent(authRequest);
    return html(Pages.consent(details, consent.handle), consent.headers);
  };

  const toWebSignIn = async (
    oauth: OAuthHelpers,
    approved: { request: AuthRequest; headers: Headers },
  ) => {
    const upstream = await oauth.beginUpstream(approved.request, { headers: approved.headers });
    const location = new URL(sessionPath, options.origin);
    location.searchParams.set("state", upstream.state);
    return redirect(location.toString(), upstream.headers, 303);
  };

  const decide = async (request: Request, oauth: OAuthHelpers) => {
    const form = await request.formData();
    const handle = String(form.get("handle") ?? "");
    if (form.get("decision") !== "approve") {
      const denied = await oauth.denyConsent(request, handle);
      return new Response(null, { status: 302, headers: denied.headers });
    }
    const approved = await oauth.approveConsent(request, handle);
    if (options.webSignIn === undefined) {
      return redirect(
        authorizationErrorRedirect(approved.request, "server_error", "Sign-in is not configured"),
        approved.headers,
      );
    }
    return toWebSignIn(oauth, approved);
  };

  const grant = async (
    oauth: OAuthHelpers,
    request: AuthRequest,
    userId: string,
    apiToken: string,
  ) => {
    const { redirectTo } = await oauth.completeAuthorization({
      request,
      userId,
      metadata: {},
      scope: request.scope,
      props: { userId, apiToken } satisfies Props,
    });
    return redirectTo;
  };

  const finishSession = async (request: Request, oauth: OAuthHelpers) => {
    const webSignIn = options.webSignIn;
    if (webSignIn === undefined) return text("Not found", 404);
    const state = new URL(request.url).searchParams.get("state") ?? "";
    const here = `${sessionPath}?${new URLSearchParams({ state })}`;
    const login = new URL(loginPath, options.origin);
    login.searchParams.set("redirect", here);
    const session = cookieOf(request, Security.sessionCookieName);
    if (session === undefined || session === "") return redirect(login.toString());
    const minted = await webSignIn.mintForSession(session).catch(() => undefined);
    if (minted === null) return redirect(login.toString());
    const resumed = await oauth
      .finishUpstream(
        new Request(new URL(here, options.origin), {
          headers: { cookie: request.headers.get("cookie") ?? "" },
        }),
      )
      .catch(async (error: unknown) => {
        await minted?.revoke();
        throw error;
      });
    if (minted === undefined) {
      return redirect(
        authorizationErrorRedirect(
          resumed.request,
          "server_error",
          "SeeLater could not issue a token",
        ),
        resumed.headers,
      );
    }
    return redirect(
      await grant(oauth, resumed.request, minted.userId, minted.token),
      resumed.headers,
    );
  };

  return async (request: Request, oauth: OAuthHelpers): Promise<Response> => {
    const { pathname } = new URL(request.url);
    try {
      if (pathname === authorizePath && request.method === "GET") {
        return await showConsent(request, oauth);
      }
      if (pathname === authorizePath && request.method === "POST") {
        return await decide(request, oauth);
      }
      if (pathname === sessionPath && request.method === "GET") {
        return await finishSession(request, oauth);
      }
      return text("Not found", 404);
    } catch (error) {
      if (error instanceof AuthorizationError && error.redirectTo !== undefined) {
        return redirect(error.redirectTo);
      }
      if (error instanceof AuthorizationError) return text(error.description, 400);
      if (error instanceof CimdFetchError) return text("This app could not be verified.", 400);
      throw error;
    }
  };
};

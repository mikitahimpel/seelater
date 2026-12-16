import * as Unauthenticated from "@seelater/web-api-client/unauthenticated";
import * as Effect from "effect/Effect";
import * as Exit from "effect/Exit";
import * as AsyncResult from "effect/reactivity/AsyncResult";
import * as AtomRegistry from "effect/reactivity/AtomRegistry";
import type { Router } from "vue-router";
import * as AuthAtoms from "./auth-atoms.ts";
import * as Routes from "./routes.ts";

const askApi = (registry: AtomRegistry.AtomRegistry): Promise<boolean | undefined> => {
  if (!registry.get(AuthAtoms.me).waiting) registry.refresh(AuthAtoms.me);
  return Effect.runPromise(
    Effect.exit(AtomRegistry.getResult(registry, AuthAtoms.me, { suspendOnWaiting: true })).pipe(
      Effect.map((exit) => (Exit.isSuccess(exit) ? true : Exit.hasDies(exit) ? undefined : false)),
    ),
  );
};

const cachedSignedIn = (registry: AtomRegistry.AtomRegistry): boolean =>
  AsyncResult.isSuccess(registry.get(AuthAtoms.me));

export const install = (router: Router, registry: AtomRegistry.AtomRegistry): (() => void) => {
  let unmountMe: (() => void) | undefined;

  let checks = 0;
  const check = () => {
    unmountMe ??= registry.mount(AuthAtoms.me);
    checks++;
    return askApi(registry).finally(() => checks--);
  };
  const signedOut = () => registry.get(AuthAtoms.signedOut);

  const removeGuard = router.beforeEach(async (to) => {
    if (Routes.isPublic(to)) {
      if (to.name !== Routes.login || signedOut()) return true;
      const status = await check();
      return status === true && !signedOut() ? Routes.returnTo(to.query) : true;
    }
    if (signedOut()) return Routes.loginFor(to.fullPath);
    if (cachedSignedIn(registry)) {
      registry.refresh(AuthAtoms.me);
      return true;
    }
    const status = await check();
    return status === false || signedOut() ? Routes.loginFor(to.fullPath) : true;
  });

  const stopListening = Unauthenticated.onUnauthenticated(registry, () => {
    registry.set(AuthAtoms.signedOut, true);
    const current = router.currentRoute.value;
    if (checks === 0 && !Routes.isPublic(current)) {
      void router.push(Routes.loginFor(current.fullPath));
    }
  });

  return () => {
    removeGuard();
    stopListening();
    unmountMe?.();
  };
};

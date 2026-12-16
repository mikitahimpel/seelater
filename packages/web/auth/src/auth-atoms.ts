import * as ApiAtoms from "@seelater/web-api-client/api-atoms";
import * as Atom from "effect/reactivity/Atom";

export const me = ApiAtoms.query(["auth"], (client) => client.auth.me());

export const signedOut: Atom.Writable<boolean> = Atom.make(false).pipe(Atom.keepAlive);

export const logout = ApiAtoms.mutation(["auth"], (client) => client.auth.logout());

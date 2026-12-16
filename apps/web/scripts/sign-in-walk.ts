import * as Path from "node:path";
import * as SignInWalk from "@seelater/web-checks/sign-in-walk";

await SignInWalk.run(Path.resolve(import.meta.dirname, ".."));

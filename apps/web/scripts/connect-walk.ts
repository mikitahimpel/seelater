import * as Path from "node:path";
import * as ConnectWalk from "@stash/web-checks/connect-walk";

await ConnectWalk.run(Path.resolve(import.meta.dirname, ".."));

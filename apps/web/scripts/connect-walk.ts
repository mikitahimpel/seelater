import * as Path from "node:path";
import * as ConnectWalk from "@seelater/web-checks/connect-walk";

await ConnectWalk.run(Path.resolve(import.meta.dirname, ".."));

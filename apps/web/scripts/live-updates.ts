import * as Path from "node:path";
import * as LiveUpdates from "@stash/web-checks/live-updates";

await LiveUpdates.run(Path.resolve(import.meta.dirname, ".."));

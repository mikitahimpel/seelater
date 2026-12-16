import * as Path from "node:path";
import * as LoadingStates from "@stash/web-checks/loading-states";

await LoadingStates.run(Path.resolve(import.meta.dirname, ".."));

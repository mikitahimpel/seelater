import * as Path from "node:path";
import * as LoadingStates from "@seelater/web-checks/loading-states";

await LoadingStates.run(Path.resolve(import.meta.dirname, ".."));

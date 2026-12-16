import * as Path from "node:path";
import * as TabSwitch from "@seelater/web-checks/tab-switch";

await TabSwitch.run(Path.resolve(import.meta.dirname, ".."));

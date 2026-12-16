import * as Path from "node:path";
import * as Screenshots from "@seelater/web-checks/screenshots";

await Screenshots.run(Path.resolve(import.meta.dirname, ".."));

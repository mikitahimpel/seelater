import * as Path from "node:path";
import * as LayoutAudit from "@seelater/web-checks/layout-audit";

await LayoutAudit.run(Path.resolve(import.meta.dirname, ".."));

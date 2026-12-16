# @seelater/config-vitest

Every package's `vitest.config.ts` merges `vitest-base.ts`:

```ts
import * as VitestBase from "@seelater/config-vitest/vitest-base";
import { defineProject, mergeConfig } from "vitest/config";

export default mergeConfig(VitestBase.base, defineProject({ test: { name: "<package>" } }));
```

The base sets `maxWorkers: 2`; a package config must not set it (`test/max-workers.test.ts`
fails otherwise).

const scope = globalThis as { browser?: unknown; chrome?: unknown };

if (scope.browser === undefined && scope.chrome !== undefined) {
  scope.browser = scope.chrome;
}

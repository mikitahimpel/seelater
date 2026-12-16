# StashAPI (packages/ios/api)

The Stash HTTP API for Swift (iOS 26, macOS 26, Swift 6.2). Models and one client per API group
are generated from `packages/contracts/api/openapi.json` by `packages/contracts/swift-gen`.
Connection, JSON coding and the event stream are hand-written.

Only `Package.swift`, this README and the hand-written files are committed. **Run `pnpm codegen`
before every build and test** (and after every contract change).

| Path | What | Committed |
|---|---|---|
| `Sources/StashAPI/StashClient.swift` | `StashClient`, requests, `StashFailure` | yes |
| `Sources/StashAPI/StashJSON.swift` | JSON coder setup, `StashDate`, `JSONValue` | yes |
| `Sources/StashAPI/StashEvents.swift` | `stash.events()`, the `GET /events` WebSocket | yes |
| `Sources/StashAPI/Generated/` | models, `stash.links`, `stash.tabs`, … and an error enum per endpoint | no |
| `Tests/StashAPITests/*.swift` | conformance and client tests | yes |
| `Tests/StashAPITests/Generated/` | type table and `fixtures.json` | no |

## Build and test (on a Mac)

```sh
pnpm install
pnpm codegen
swift build --package-path packages/ios/api
swift test --package-path packages/ios/api
```

## Use

```swift
let stash = StashClient(baseURL: URL(string: "https://stash.example.com/api")!) {
    await keychain.deviceToken()
}
let page = try await stash.links.list(status: .new, limit: 20)
do {
    let link = try await stash.links.get(id: LinkID("link-1"))
} catch .notFound {
}
for try await event in stash.events() { … }
```

- `Link` shares its name with SwiftUI's `Link`: write `StashAPI.Link` where both are imported.
- An optional property the server sends as `null` and one it omits are both `nil`. A required
  nullable property is encoded as `null`.
- `fixturesRoundTripThroughTheSwiftTypes` decodes every TypeScript fixture and encodes it back to
  the same JSON (ignoring `null`s); a failure is real drift between contracts and Swift.
- Dates are `2026-01-02T03:04:05.000Z` (milliseconds, `Z`), written back unchanged
  (`links.list(updatedSince:)` relies on it).

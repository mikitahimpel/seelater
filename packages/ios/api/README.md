# SeeLaterAPI (packages/ios/api)

The SeeLater HTTP API for Swift (iOS 26, macOS 26, Swift 6.2). Models and one client per API group
are generated from `packages/contracts/api/openapi.json` by `packages/contracts/swift-gen`;
connection, JSON coding and the event stream are hand-written.

**Run `pnpm codegen` before every build and test** and after every contract change.

| Path | What | Committed |
|---|---|---|
| `Sources/SeeLaterAPI/SeeLaterClient.swift` | `SeeLaterClient`, requests, `SeeLaterFailure` | yes |
| `Sources/SeeLaterAPI/SeeLaterJSON.swift` | JSON coder, `SeeLaterDate`, `JSONValue` | yes |
| `Sources/SeeLaterAPI/SeeLaterEvents.swift` | `seelater.events()`, the `GET /events` WebSocket | yes |
| `Sources/SeeLaterAPI/Generated/` | models, `seelater.links`, `seelater.tabs`, …, error enum per endpoint | no |
| `Tests/SeeLaterAPITests/*.swift` | conformance and client tests | yes |
| `Tests/SeeLaterAPITests/Generated/` | type table and `fixtures.json` | no |

```sh
pnpm install && pnpm codegen
swift build --package-path packages/ios/api
swift test --package-path packages/ios/api
```

```swift
let seeLater = SeeLaterClient(baseURL: URL(string: "https://seelater.example.com/api")!) {
    await keychain.deviceToken()
}
let page = try await seelater.links.list(status: .new, limit: 20)
for try await event in seelater.events() { … }
```

- `Link` clashes with SwiftUI's `Link`: write `SeeLaterAPI.Link`.
- An optional property the server sends as `null` and one it omits are both `nil`; a required
  nullable property encodes as `null`.
- `fixturesRoundTripThroughTheSwiftTypes` decodes every TypeScript fixture and re-encodes it to
  the same JSON (ignoring `null`s); a failure is real drift between contracts and Swift.
- Dates are `2026-01-02T03:04:05.000Z` (milliseconds, `Z`), written back unchanged
  (`links.list(updatedSince:)` relies on it).

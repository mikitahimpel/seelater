// swift-tools-version: 6.2
import PackageDescription

// The SeeLater HTTP API for Swift. `Sources/SeeLaterAPI/Generated` and `Tests/SeeLaterAPITests/Generated`
// are written by `pnpm codegen` (apps/codegen) from packages/contracts/api/openapi.json and are
// not committed: run it before every build and test.
let package = Package(
    name: "SeeLaterAPI",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "SeeLaterAPI", targets: ["SeeLaterAPI"]),
    ],
    targets: [
        .target(name: "SeeLaterAPI"),
        .testTarget(
            name: "SeeLaterAPITests",
            dependencies: ["SeeLaterAPI"],
            exclude: ["Generated/fixtures.json"]
        ),
    ]
)

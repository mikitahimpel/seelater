// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "StashPlatform",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "StashPlatform", targets: ["StashPlatform"]),
    ],
    targets: [
        .target(name: "StashPlatform"),
        .testTarget(name: "StashPlatformTests", dependencies: ["StashPlatform"]),
    ]
)

// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "StashUI",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "StashUI", targets: ["StashUI"]),
    ],
    targets: [
        .target(name: "StashUI", resources: [.process("Resources")]),
        .testTarget(name: "StashUIUnitTests", dependencies: ["StashUI"]),
    ]
)

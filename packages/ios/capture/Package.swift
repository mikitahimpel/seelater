// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "StashCapture",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "StashCapture", targets: ["StashCapture"]),
    ],
    dependencies: [
        .package(path: "../api"),
        .package(path: "../platform"),
        .package(path: "../ui"),
    ],
    targets: [
        .target(
            name: "StashCapture",
            dependencies: [
                .product(name: "StashAPI", package: "api"),
                .product(name: "StashPlatform", package: "platform"),
                .product(name: "StashUI", package: "ui"),
            ]
        ),
        .testTarget(name: "StashCaptureTests", dependencies: ["StashCapture"]),
    ]
)

// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "StashDigest",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "StashDigest", targets: ["StashDigest"]),
    ],
    dependencies: [
        .package(path: "../api"),
        .package(path: "../platform"),
        .package(path: "../ui"),
    ],
    targets: [
        .target(
            name: "StashDigest",
            dependencies: [
                .product(name: "StashAPI", package: "api"),
                .product(name: "StashPlatform", package: "platform"),
                .product(name: "StashUI", package: "ui"),
            ]
        ),
        .testTarget(name: "StashDigestTests", dependencies: ["StashDigest"]),
    ]
)

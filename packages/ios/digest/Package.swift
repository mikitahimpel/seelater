// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SeeLaterDigest",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "SeeLaterDigest", targets: ["SeeLaterDigest"]),
    ],
    dependencies: [
        .package(path: "../api"),
        .package(path: "../platform"),
        .package(path: "../ui"),
    ],
    targets: [
        .target(
            name: "SeeLaterDigest",
            dependencies: [
                .product(name: "SeeLaterAPI", package: "api"),
                .product(name: "SeeLaterPlatform", package: "platform"),
                .product(name: "SeeLaterUI", package: "ui"),
            ]
        ),
        .testTarget(name: "SeeLaterDigestTests", dependencies: ["SeeLaterDigest"]),
    ]
)

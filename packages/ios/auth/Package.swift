// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SeeLaterAuth",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "SeeLaterAuth", targets: ["SeeLaterAuth"]),
    ],
    dependencies: [
        .package(path: "../api"),
        .package(path: "../platform"),
        .package(path: "../ui"),
    ],
    targets: [
        .target(
            name: "SeeLaterAuth",
            dependencies: [
                .product(name: "SeeLaterAPI", package: "api"),
                .product(name: "SeeLaterPlatform", package: "platform"),
                .product(name: "SeeLaterUI", package: "ui"),
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(name: "SeeLaterAuthTests", dependencies: ["SeeLaterAuth"]),
    ]
)

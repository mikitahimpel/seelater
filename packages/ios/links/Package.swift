// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SeeLaterLinks",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "SeeLaterLinks", targets: ["SeeLaterLinks"]),
    ],
    dependencies: [
        .package(path: "../api"),
        .package(path: "../platform"),
        .package(path: "../ui"),
    ],
    targets: [
        .target(
            name: "SeeLaterLinks",
            dependencies: [
                .product(name: "SeeLaterAPI", package: "api"),
                .product(name: "SeeLaterPlatform", package: "platform"),
                .product(name: "SeeLaterUI", package: "ui"),
            ]
        ),
        .testTarget(name: "SeeLaterLinksTests", dependencies: ["SeeLaterLinks"]),
    ]
)

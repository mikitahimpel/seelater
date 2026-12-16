// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SeeLaterCapture",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "SeeLaterCapture", targets: ["SeeLaterCapture"]),
    ],
    dependencies: [
        .package(path: "../api"),
        .package(path: "../platform"),
        .package(path: "../ui"),
    ],
    targets: [
        .target(
            name: "SeeLaterCapture",
            dependencies: [
                .product(name: "SeeLaterAPI", package: "api"),
                .product(name: "SeeLaterPlatform", package: "platform"),
                .product(name: "SeeLaterUI", package: "ui"),
            ]
        ),
        .testTarget(name: "SeeLaterCaptureTests", dependencies: ["SeeLaterCapture"]),
    ]
)

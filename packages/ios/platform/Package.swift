// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SeeLaterPlatform",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "SeeLaterPlatform", targets: ["SeeLaterPlatform"]),
    ],
    targets: [
        .target(name: "SeeLaterPlatform"),
        .testTarget(name: "SeeLaterPlatformTests", dependencies: ["SeeLaterPlatform"]),
    ]
)

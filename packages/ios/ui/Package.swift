// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SeeLaterUI",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "SeeLaterUI", targets: ["SeeLaterUI"]),
    ],
    targets: [
        .target(name: "SeeLaterUI", resources: [.process("Resources")]),
        .testTarget(name: "SeeLaterUIUnitTests", dependencies: ["SeeLaterUI"]),
    ]
)

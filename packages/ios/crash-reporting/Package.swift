// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SeeLaterCrashReporting",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "SeeLaterCrashReporting", targets: ["SeeLaterCrashReporting"]),
    ],
    dependencies: [
        .package(url: "https://github.com/getsentry/sentry-cocoa", exact: "9.37.1"),
    ],
    targets: [
        .target(
            name: "SeeLaterCrashReporting",
            dependencies: [.product(name: "Sentry", package: "sentry-cocoa")]
        ),
        .testTarget(
            name: "SeeLaterCrashReportingTests",
            dependencies: ["SeeLaterCrashReporting"]
        ),
    ]
)

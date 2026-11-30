// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "OpenKrakenKit",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "OpenKrakenCore",
            targets: ["OpenKrakenCore"]
        )
    ],
    targets: [
        .target(
            name: "OpenKrakenCore",
            path: "Sources/OpenKrakenCore"
        ),
        .testTarget(
            name: "OpenKrakenCoreTests",
            dependencies: ["OpenKrakenCore"],
            path: "Tests/OpenKrakenCoreTests"
        )
    ]
)

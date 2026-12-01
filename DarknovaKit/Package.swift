// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "DarknovaKit",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "DarknovaCore",
            targets: ["DarknovaCore"]
        )
    ],
    targets: [
        .target(
            name: "DarknovaCore",
            path: "Sources/DarknovaCore"
        ),
        .testTarget(
            name: "DarknovaCoreTests",
            dependencies: ["DarknovaCore"],
            path: "Tests/DarknovaCoreTests"
        )
    ]
)

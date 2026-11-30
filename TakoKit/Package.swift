// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "TakoKit",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "TakoCore",
            targets: ["TakoCore"]
        )
    ],
    targets: [
        .target(
            name: "TakoCore",
            path: "Sources/TakoCore"
        ),
        .testTarget(
            name: "TakoCoreTests",
            dependencies: ["TakoCore"],
            path: "Tests/TakoCoreTests"
        )
    ]
)

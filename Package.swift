// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DuoBar",
    defaultLocalization: "zh-Hans",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "DuoBar",
            path: "Sources/DuoBar",
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "DuoBarTests",
            dependencies: ["DuoBar"]
        )
    ]
)

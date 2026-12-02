// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "KoboHighlights",
    platforms: [
        .macOS(.v14)
    ],
    targets: [
        .executableTarget(
            name: "KoboHighlights",
            path: "Sources/KoboHighlights"
        )
    ]
)

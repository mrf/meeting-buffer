// swift-tools-version:5.7
import PackageDescription

let package = Package(
    name: "mtg",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "mtg",
            path: "Sources/mtg"
        )
    ]
)

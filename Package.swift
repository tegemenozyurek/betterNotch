// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "BetterNotch",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "BetterNotch",
            path: "Sources/BetterNotch"
        )
    ]
)

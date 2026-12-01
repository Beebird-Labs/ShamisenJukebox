// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "ShamisenJukebox",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "ShamisenJukebox",
            path: "Sources/ShamisenJukebox"
        )
    ]
)

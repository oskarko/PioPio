// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PioPio",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "PioPio", path: "Sources/PioPio")
    ]
)

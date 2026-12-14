// swift-tools-version: 6.2
import PackageDescription

// PioPioCore holds the pure, testable logic: idle policy, sessions, automation rules,
// battery rules, hot key presets, usage history and settings. The app itself is built
// from project.yml (XcodeGen) and links this package; `swift test` runs the core tests.
let package = Package(
    name: "PioPioCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "PioPioCore", targets: ["PioPioCore"]),
    ],
    targets: [
        .target(name: "PioPioCore", path: "Sources/PioPioCore"),
        .testTarget(name: "PioPioCoreTests", dependencies: ["PioPioCore"], path: "Tests/PioPioCoreTests"),
    ]
)

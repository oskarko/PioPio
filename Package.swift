// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PioPio",
    platforms: [.macOS(.v14)],
    targets: [
        // Pure, testable logic: idle policy, sessions, battery rules, hot key presets, settings.
        .target(name: "PioPioCore", path: "Sources/PioPioCore"),
        // The menu bar app: AppKit, IOKit, Carbon and SwiftUI glue.
        .executableTarget(name: "PioPio", dependencies: ["PioPioCore"], path: "Sources/PioPio"),
        .testTarget(name: "PioPioCoreTests", dependencies: ["PioPioCore"], path: "Tests/PioPioCoreTests"),
    ]
)

// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "TeleportCursor",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "TeleportCore"),
        .executableTarget(name: "TeleportCursor", dependencies: ["TeleportCore"]),
        // Tests without XCTest, which does not ship with the Command Line Tools.
        .executableTarget(name: "Checks", dependencies: ["TeleportCore"]),
    ]
)

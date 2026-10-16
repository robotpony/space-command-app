// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SpaceCommand",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "SpaceCommandCore", targets: ["SpaceCommandCore"]),
        .executable(name: "sc-snapshot", targets: ["sc-snapshot"]),
    ],
    targets: [
        // Pure Swift, no I/O: parsers, mutations, the model and anchors.
        .target(name: "SpaceCommandCore"),

        // Developer tool: walks a folder with Core's parsers and prints the
        // warped-command snapshot shape, for diffing (design/warped-command-snapshot.md).
        .executableTarget(name: "sc-snapshot", dependencies: ["SpaceCommandCore"]),

        .testTarget(
            name: "SpaceCommandCoreTests",
            dependencies: ["SpaceCommandCore"],
            resources: [.copy("Fixtures")]
        ),
    ]
)

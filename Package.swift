// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SpaceCommand",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "SpaceCommandCore", targets: ["SpaceCommandCore"]),
        .library(name: "SpaceCommandIndex", targets: ["SpaceCommandIndex"]),
        .library(name: "SpaceCommandLicence", targets: ["SpaceCommandLicence"]),
        .executable(name: "sc-snapshot", targets: ["sc-snapshot"]),
        .executable(name: "sc-licence", targets: ["sc-licence"]),
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift.git", exact: "7.11.1"),
    ],
    targets: [
        // Pure Swift, no I/O: parsers, mutations, the model and anchors.
        .target(name: "SpaceCommandCore"),

        // The disposable cache and everything that reads the disk: root
        // access, FSEvents, the scanner, projects and health, in GRDB.
        .target(
            name: "SpaceCommandIndex",
            dependencies: ["SpaceCommandCore", .product(name: "GRDB", package: "GRDB.swift")]
        ),

        // Pure, like Core: reads and checks licence keys offline, and signs
        // them for sc-licence. Foundation and CryptoKit only. The direct
        // build links it; the store build doesn't (docs/design/licensing/).
        .target(name: "SpaceCommandLicence"),

        // Developer tool: walks a folder with Core's parsers and prints what
        // they found as JSON (docs/design/warped-command-snapshot.md).
        .executableTarget(name: "sc-snapshot", dependencies: ["SpaceCommandCore", "SpaceCommandIndex"]),

        // Developer tool: makes the licence key pair (kept in the login
        // Keychain), issues comp and beta keys by hand, checks keys, and
        // writes the test vectors the PHP signer shares.
        .executableTarget(name: "sc-licence", dependencies: ["SpaceCommandLicence"]),

        .testTarget(
            name: "SpaceCommandCoreTests",
            dependencies: ["SpaceCommandCore"],
            resources: [.copy("Fixtures")]
        ),
        .testTarget(
            name: "SpaceCommandIndexTests",
            dependencies: ["SpaceCommandIndex", "SpaceCommandCore"]
        ),
        .testTarget(
            name: "SpaceCommandLicenceTests",
            dependencies: ["SpaceCommandLicence"],
            resources: [.copy("vectors.json")]
        ),
    ]
)

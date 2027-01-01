// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "BoardySmoke",
    platforms: [.iOS(.v15)],
    products: [
        .library(name: "BoardySmoke", targets: ["BoardySmoke"]),
        .library(name: "BoardySmokeSwift5", targets: ["BoardySmokeSwift5"]),
    ],
    dependencies: [
        .package(path: "../.."),
    ],
    targets: [
        .target(
            name: "BoardySmoke",
            dependencies: [
                .product(name: "Boardy", package: "boardy"),
            ],
            path: "Sources/BoardySmoke",
            swiftSettings: [.swiftLanguageMode(.v6)]
        ),
        .target(
            name: "BoardySmokeSwift5",
            dependencies: [
                .product(name: "Boardy", package: "boardy"),
            ],
            path: "Sources/BoardySmokeSwift5",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ],
    swiftLanguageModes: [.v5, .v6]
)

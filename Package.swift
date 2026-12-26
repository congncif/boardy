// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "Boardy",
    platforms: [.iOS(.v15)],
    products: [
        .library(name: "Boardy", targets: ["Boardy"]),
        .library(name: "BoardyLegacy", targets: ["BoardyLegacy"]),
    ],
    dependencies: [
        .package(
            url: "https://github.com/congncif/UIComposable.git",
            exact: "1.1.0"
        ),
    ],
    targets: [
        .target(
            name: "Boardy",
            dependencies: [
                .product(
                    name: "UIComposableCore",
                    package: "uicomposable"
                ),
            ],
            path: "Boardy"
        ),
        .target(name: "BoardyLegacy", dependencies: ["Boardy"], path: "BoardyLegacy"),
        .testTarget(
            name: "BoardyTests",
            dependencies: ["Boardy", "BoardyLegacy", .product(name: "UIComposableCore", package: "uicomposable")],
            path: "Example/Tests",
            exclude: ["Info.plist", "CompileFailures", "ContractFailures"]
        ),
    ],
    swiftLanguageModes: [.v5]
)

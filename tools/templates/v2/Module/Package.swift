// swift-tools-version: 6.4
import PackageDescription

let boardy: Target.Dependency = .product(name: "Boardy", package: "Boardy")

let package = Package(
    name: "___MODULE___",
    defaultLocalization: "en",
    platforms: [.iOS(.v15)],
    products: [
        .library(name: "___MODULE___", targets: ["___MODULE___"]),
        .library(name: "___MODULE___Plugins", targets: ["___MODULE___Plugins"])
    ],
    dependencies: [.package(name: "Boardy", path: "___BOARDY_PATH___")],
    targets: [
        .target(name: "___MODULE___", dependencies: [boardy], path: "IO"),
        .target(name: "___MODULE___Plugins", dependencies: [boardy, "___MODULE___"], path: "Sources")
    ],
    swiftLanguageModes: [.v5]
)

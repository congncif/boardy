// swift-tools-version: 6.4
import PackageDescription

let boardy: Target.Dependency = .product(name: "Boardy", package: "Boardy")
let features = ["Authentication", "Dashboard", "EmployeeManagement"]

func plugin(_ name: String, storyboard: String, imports: [Target.Dependency] = []) -> Target {
    .target(
        name: name + "Plugins",
        dependencies: [boardy, .target(name: name)] + imports,
        path: name + "/Sources",
        exclude: ["swiftgen.yml"],
        resources: [.process("Resources"), .process("Components/Microboards/" + storyboard)]
    )
}

let package = Package(
    name: "BoardyExampleFeatures",
    defaultLocalization: "en",
    platforms: [.iOS(.v15)],
    products: [
        .library(name: "BoardyExampleFeatures", targets: features + features.map { $0 + "Plugins" })
    ],
    dependencies: [.package(name: "Boardy", path: "../..")],
    targets: features.map { name in
        .target(name: name,
                dependencies: [boardy] + (name == "Dashboard" ? [.target(name: "Authentication")] : []),
                path: name + "/IO")
    } + [
        plugin("Authentication", storyboard: "Login/LoginViewController.storyboard"),
        plugin("EmployeeManagement", storyboard: "List/EmployeeListViewController.storyboard", imports: ["Authentication"]),
        plugin("Dashboard", storyboard: "DashboardViewController.storyboard", imports: ["Authentication", "EmployeeManagement"]),
        .testTarget(
            name: "ExampleFeatureTests",
            dependencies: [boardy] + (features + features.map { $0 + "Plugins" }).map { .target(name: $0) },
            path: "Tests"
        )
    ],
    swiftLanguageModes: [.v5]
)

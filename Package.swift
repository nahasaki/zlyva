// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Zlyva",
    platforms: [.macOS("27.0")],
    products: [
        .library(name: "ZlyvaCore", targets: ["ZlyvaCore"]),
        .library(name: "ZlyvaSaver", type: .dynamic, targets: ["ZlyvaSaver"]),
    ],
    targets: [
        .target(name: "ZlyvaCore"),
        .target(
            name: "ZlyvaSaver",
            dependencies: ["ZlyvaCore"],
            linkerSettings: [.linkedFramework("ScreenSaver")]
        ),
        .testTarget(name: "ZlyvaCoreTests", dependencies: ["ZlyvaCore"]),
    ]
)

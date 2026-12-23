// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Zlyva",
    platforms: [.macOS("27.0")],
    products: [
        .executable(name: "ZlyvaPreview", targets: ["ZlyvaPreview"]),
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
        .executableTarget(name: "ZlyvaPreview", dependencies: ["ZlyvaCore"]),
        .testTarget(name: "ZlyvaCoreTests", dependencies: ["ZlyvaCore"]),
        .testTarget(name: "ZlyvaSaverTests", dependencies: ["ZlyvaCore", "ZlyvaSaver"]),
    ]
)

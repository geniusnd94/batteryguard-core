// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "BatteryGuardCore",
    platforms: [
        .iOS(.v16),
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "BatteryGuardCore",
            targets: ["BatteryGuardCore"]
        )
    ],
    targets: [
        .target(
            name: "BatteryGuardCore",
            dependencies: []
        ),
        .executableTarget(
            name: "BatteryGuardCoreSelfTest",
            dependencies: ["BatteryGuardCore"]
        ),
        .testTarget(
            name: "BatteryGuardCoreTests",
            dependencies: ["BatteryGuardCore"]
        )
    ]
)

// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "MonitorCore",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "MonitorCore", targets: ["MonitorCore"]),
        .executable(name: "monitor-probe", targets: ["monitor-probe"]),
    ],
    targets: [
        .target(
            name: "MonitorCore",
            linkerSettings: [.linkedFramework("IOKit")]
        ),
        .executableTarget(name: "monitor-probe", dependencies: ["MonitorCore"]),
        .testTarget(name: "MonitorCoreTests", dependencies: ["MonitorCore"]),
    ]
)

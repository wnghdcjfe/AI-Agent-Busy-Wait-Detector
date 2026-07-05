// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "AI-Agent-Busy-Wait-Detector",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "AgentHeatCore", targets: ["AgentHeatCore"]),
        .executable(name: "agent-heat", targets: ["agent-heat"]),
        .executable(name: "AgentHeatMonitor", targets: ["AgentHeatMonitor"])
    ],
    targets: [
        .target(name: "AgentHeatCore"),
        .executableTarget(
            name: "agent-heat",
            dependencies: ["AgentHeatCore"]
        ),
        .executableTarget(
            name: "AgentHeatMonitor",
            dependencies: ["AgentHeatCore"]
        ),
        .testTarget(
            name: "AgentHeatCoreTests",
            dependencies: ["AgentHeatCore"]
        )
    ]
)


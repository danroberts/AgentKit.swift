// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "AIRadio",
    platforms: [.macOS(.v15)],
    products: [
        .executable(name: "AIRadio", targets: ["AIRadio"]),
    ],
    dependencies: [
        .package(path: "../../"),
    ],
    targets: [
        .executableTarget(
            name: "AIRadio",
            dependencies: [
                .product(name: "AgentKit", package: "swift-agents"),
                .product(name: "AgentKitAnthropic", package: "swift-agents"),
            ],
            path: "Sources"
        ),
    ]
)

// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "AgentKit.swift",
    platforms: [
        .macOS(.v15),
        .iOS(.v18),
    ],
    products: [
        .library(name: "AgentKit", targets: ["AgentKit"]),
        .library(name: "AgentKitAnthropic", targets: ["AgentKitAnthropic"]),
        .library(name: "AgentKitOpenAI", targets: ["AgentKitOpenAI"]),
        .library(name: "AgentKitGRDB", targets: ["AgentKitGRDB"]),
        .library(name: "AgentKitTesting", targets: ["AgentKitTesting"]),
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "7.0.0"),
        .package(url: "https://github.com/jamesrochabrun/SwiftAnthropic.git", from: "2.2.0"),
        .package(url: "https://github.com/jamesrochabrun/SwiftOpenAI.git", from: "4.4.0"),
    ],
    targets: [
        // MARK: - Core
        .target(
            name: "AgentKit",
            dependencies: []
        ),

        // MARK: - Provider: Anthropic
        .target(
            name: "AgentKitAnthropic",
            dependencies: [
                "AgentKit",
                .product(name: "SwiftAnthropic", package: "SwiftAnthropic"),
            ]
        ),

        // MARK: - Provider: OpenAI
        .target(
            name: "AgentKitOpenAI",
            dependencies: [
                "AgentKit",
                .product(name: "SwiftOpenAI", package: "SwiftOpenAI"),
            ]
        ),

        // MARK: - Persistence: GRDB
        .target(
            name: "AgentKitGRDB",
            dependencies: [
                "AgentKit",
                .product(name: "GRDB", package: "GRDB.swift"),
            ]
        ),

        // MARK: - Testing
        .target(
            name: "AgentKitTesting",
            dependencies: [
                "AgentKit",
            ]
        ),

        // MARK: - Tests
        .testTarget(
            name: "AgentKitTests",
            dependencies: ["AgentKit", "AgentKitTesting"]
        ),
        .testTarget(
            name: "AgentKitAnthropicTests",
            dependencies: ["AgentKitAnthropic", "AgentKitTesting"]
        ),
        .testTarget(
            name: "AgentKitOpenAITests",
            dependencies: ["AgentKitOpenAI", "AgentKitTesting"]
        ),
        .testTarget(
            name: "AgentKitGRDBTests",
            dependencies: ["AgentKitGRDB", "AgentKitTesting"]
        ),
    ]
)

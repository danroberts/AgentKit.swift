import os.log

/// Structured logging for agent operations using OSLog.
///
/// Uses the `com.swift-agents` subsystem with per-agent categories.
///
/// Usage:
/// ```swift
/// let logger = AgentLogger(agentID: "music-researcher")
/// logger.info("Starting research phase")
/// logger.debug("Found \(count) results")
/// ```
public struct AgentLogger: Sendable {
    private let logger: Logger

    public static let subsystem = "com.swift-agents"

    public init(agentID: String) {
        self.logger = Logger(subsystem: Self.subsystem, category: agentID)
    }

    public init(category: String) {
        self.logger = Logger(subsystem: Self.subsystem, category: category)
    }

    public func debug(_ message: String) {
        logger.debug("\(message, privacy: .public)")
    }

    public func info(_ message: String) {
        logger.info("\(message, privacy: .public)")
    }

    public func warning(_ message: String) {
        logger.warning("\(message, privacy: .public)")
    }

    public func error(_ message: String) {
        logger.error("\(message, privacy: .public)")
    }

    public func critical(_ message: String) {
        logger.critical("\(message, privacy: .public)")
    }
}

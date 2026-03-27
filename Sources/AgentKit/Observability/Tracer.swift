import Foundation

/// A trace record for a single agent operation.
public struct AgentTrace: Sendable, Codable {
    public let agentID: String
    public let runID: String
    public let inputTokens: Int
    public let outputTokens: Int
    public let cachedInputTokens: Int
    public let estimatedCost: Double
    public let stepCount: Int
    public let latency: TimeInterval
    public let timestamp: Date

    public init(
        agentID: String,
        runID: String,
        inputTokens: Int,
        outputTokens: Int,
        cachedInputTokens: Int = 0,
        estimatedCost: Double = 0,
        stepCount: Int,
        latency: TimeInterval,
        timestamp: Date = Date()
    ) {
        self.agentID = agentID
        self.runID = runID
        self.inputTokens = inputTokens
        self.outputTokens = outputTokens
        self.cachedInputTokens = cachedInputTokens
        self.estimatedCost = estimatedCost
        self.stepCount = stepCount
        self.latency = latency
        self.timestamp = timestamp
    }
}

/// Protocol for recording and querying agent execution traces.
public protocol AgentTracer: Sendable {
    func record(_ trace: AgentTrace) async
    func traces(since date: Date) async -> [AgentTrace]
}

/// A no-op tracer that discards all traces. Used as the default.
public struct NoOpTracer: AgentTracer, Sendable {
    public init() {}

    public func record(_ trace: AgentTrace) async {}
    public func traces(since date: Date) async -> [AgentTrace] { [] }
}

/// An in-memory tracer for testing and development.
public actor InMemoryTracer: AgentTracer {
    private var recorded: [AgentTrace] = []

    public init() {}

    public func record(_ trace: AgentTrace) {
        recorded.append(trace)
    }

    public func traces(since date: Date) -> [AgentTrace] {
        recorded.filter { $0.timestamp >= date }
    }

    public var allTraces: [AgentTrace] { recorded }
}

extension Array where Element == AgentTrace {
    /// Compute the cache hit rate across all traces.
    public var cacheHitRate: Double {
        let totalInput = reduce(0) { $0 + $1.inputTokens + $1.cachedInputTokens }
        guard totalInput > 0 else { return 0 }
        let cached = reduce(0) { $0 + $1.cachedInputTokens }
        return Double(cached) / Double(totalInput)
    }

    /// Total estimated cost across all traces.
    public var totalCost: Double {
        reduce(0) { $0 + $1.estimatedCost }
    }
}

import Foundation

/// Metrics for a single step in an agent execution.
public struct StepMetrics: Sendable, Codable {
    public var stepIndex: Int
    public var tokenUsage: TokenUsage
    public var latency: TimeInterval
    public var model: String
    public var toolCalls: [String]
    public var timestamp: Date

    public init(
        stepIndex: Int = 0,
        tokenUsage: TokenUsage = TokenUsage(),
        latency: TimeInterval = 0,
        model: String = "",
        toolCalls: [String] = [],
        timestamp: Date = Date()
    ) {
        self.stepIndex = stepIndex
        self.tokenUsage = tokenUsage
        self.latency = latency
        self.model = model
        self.toolCalls = toolCalls
        self.timestamp = timestamp
    }
}

/// Aggregated metrics across all steps of an agent run.
public struct RunMetrics: Sendable, Codable {
    public var steps: [StepMetrics]

    public init(steps: [StepMetrics] = []) {
        self.steps = steps
    }

    /// Total token usage across all steps.
    public var totalTokenUsage: TokenUsage {
        steps.reduce(TokenUsage()) { $0 + $1.tokenUsage }
    }

    /// Total tokens (input + output) across all steps.
    public var tokenCount: Int { totalTokenUsage.totalTokens }

    /// Total latency across all steps.
    public var totalLatency: TimeInterval {
        steps.reduce(0) { $0 + $1.latency }
    }

    /// Number of steps executed.
    public var stepCount: Int { steps.count }

    /// Estimated cost based on a cost calculator.
    public func estimatedCost(calculator: CostCalculator) -> Decimal {
        steps.reduce(Decimal.zero) { total, step in
            total + (calculator.cost(for: step.tokenUsage, model: ModelID(step.model)) ?? .zero)
        }
    }
}

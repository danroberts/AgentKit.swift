import Foundation

/// A declarative pipeline of agent execution steps.
///
/// Usage:
/// ```swift
/// let pipeline = Pipeline("my_pipeline") {
///     Parallel {
///         MusicResearcherAgent()
///         NewsResearcherAgent()
///     }
///     Step(ProducerAgent())
///     Progressive(DJAgent(), lookahead: 2)
/// }
/// .checkpoint(.afterEachStep)
/// .costBudget(.daily(cents: 50))
/// ```
public struct Pipeline: Sendable {
    public let name: String
    public let steps: [PipelineStep]
    public var checkpointPolicy: CheckpointPolicy
    public var traceConfig: TraceConfig
    public var costBudgetConfig: CostBudget

    public init(_ name: String, @PipelineBuilder _ build: () -> [PipelineStep]) {
        self.name = name
        self.steps = build()
        self.checkpointPolicy = .none
        self.traceConfig = .disabled
        self.costBudgetConfig = .unlimited
    }

    // MARK: - Modifiers

    /// Set the checkpoint policy.
    public func checkpoint(_ policy: CheckpointPolicy) -> Pipeline {
        var copy = self
        copy.checkpointPolicy = policy
        return copy
    }

    /// Set the trace configuration.
    public func trace(_ config: TraceConfig) -> Pipeline {
        var copy = self
        copy.traceConfig = config
        return copy
    }

    /// Set the cost budget.
    public func costBudget(_ budget: CostBudget) -> Pipeline {
        var copy = self
        copy.costBudgetConfig = budget
        return copy
    }

    // MARK: - Execution

    /// Execute the pipeline.
    public func run(context: AgentContext) async throws -> PipelineSession {
        let runner = AgentRunner()

        for step in steps {
            try Task.checkCancellation()

            switch step {
            case .single(let agent):
                _ = try await runner.run(agent: agent, context: context)

            case .parallel(let agents):
                try await withThrowingTaskGroup(of: Void.self) { group in
                    for agent in agents {
                        group.addTask {
                            _ = try await runner.run(agent: agent, context: context)
                        }
                    }
                    try await group.waitForAll()
                }

            case .progressive(let agent, let lookahead):
                // Progressive execution: run the agent `lookahead` times
                // In a real implementation, this would iterate over input items
                for _ in 0..<lookahead {
                    try Task.checkCancellation()
                    _ = try await runner.run(agent: agent, context: context)
                }
            }
        }

        let metrics = await context.metrics
        return PipelineSession(metrics: metrics, messageStore: context.messageStore)
    }
}

/// Checkpoint policy for pipeline execution.
public enum CheckpointPolicy: Sendable, Hashable {
    case none
    case afterEachStep
    case afterEachPhase
}

/// Trace configuration for pipeline execution.
public enum TraceConfig: Sendable {
    case disabled
    case enabled(level: TraceLevel)
}

/// Trace verbosity level.
public enum TraceLevel: Sendable, Hashable {
    case debug
    case info
    case error
}

/// A step in a pipeline execution graph.
public enum PipelineStep: Sendable {
    /// Execute a single agent.
    case single(any Agent)
    /// Execute multiple agents in parallel.
    case parallel([any Agent])
    /// Execute an agent progressively (once per input item, with lookahead).
    case progressive(any Agent, lookahead: Int)
}

/// A single agent step in a pipeline.
public struct Step: Sendable {
    public let step: PipelineStep

    public init(_ agent: any Agent) {
        self.step = .single(agent)
    }
}

/// A parallel execution block in a pipeline.
public struct Parallel: Sendable {
    public let step: PipelineStep

    public init(_ agents: [any Agent]) {
        self.step = .parallel(agents)
    }

    public init(@ParallelBuilder _ build: () -> [any Agent]) {
        self.step = .parallel(build())
    }
}

/// A progressive execution step (segment-by-segment with lookahead).
public struct Progressive: Sendable {
    public let step: PipelineStep

    public init(_ agent: any Agent, lookahead: Int = 1) {
        self.step = .progressive(agent, lookahead: lookahead)
    }
}

/// Result builder for parallel agent blocks.
@resultBuilder
public struct ParallelBuilder {
    public static func buildBlock(_ components: any Agent...) -> [any Agent] {
        components
    }
}

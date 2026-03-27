/// Errors that can occur during agent execution.
public enum AgentError: Error, Sendable {
    /// The LLM provider returned an error.
    case providerError(underlying: any Error, requestID: String?)
    /// A tool failed to execute.
    case toolExecutionFailed(toolName: String, underlying: any Error)
    /// The agent exceeded its maximum iteration count.
    case maxIterationsExceeded(Int)
    /// A checkpoint operation failed.
    case checkpointFailed(underlying: any Error)
    /// Invalid configuration.
    case invalidConfiguration(String)
    /// The operation was cancelled.
    case cancelled
    /// A handoff to another agent failed.
    case handoffFailed(targetAgentID: String, reason: String)
    /// The cost budget was exceeded.
    case costBudgetExceeded(budgetCents: Int, actualCents: Int)
    /// The requested tool was not found.
    case toolNotFound(String)
}

/// Events emitted during streaming agent execution.
public enum AgentEvent: Sendable {
    /// A text delta from the model.
    case textDelta(String)
    /// A tool call has started.
    case toolCallStarted(name: String, id: String)
    /// A tool call completed with a result.
    case toolCallCompleted(name: String, result: String)
    /// A step completed with metrics.
    case stepCompleted(StepMetrics)
    /// The agent produced a final output.
    case finalOutput(Message, RunMetrics)
    /// The agent requested a handoff.
    case handoff(HandoffRequest)
}

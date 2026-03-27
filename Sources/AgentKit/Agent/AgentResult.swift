/// The result of an agent execution.
public enum AgentResult: Sendable {
    /// The agent produced a final output.
    case finalOutput(Message, RunMetrics)
    /// The agent wants to hand off to another agent.
    case handoff(HandoffRequest)
    /// The agent needs user input to continue.
    case requiresInput(String)
}

/// A request to hand off execution to another agent.
public struct HandoffRequest: Sendable {
    public let targetAgentID: String
    public let conversation: Conversation
    public let metadata: [String: String]

    public init(
        targetAgentID: String,
        conversation: Conversation = Conversation(),
        metadata: [String: String] = [:]
    ) {
        self.targetAgentID = targetAgentID
        self.conversation = conversation
        self.metadata = metadata
    }
}

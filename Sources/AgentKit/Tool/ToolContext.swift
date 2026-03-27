/// Context passed to tool execution, providing agent identity and cancellation.
public struct ToolContext: Sendable {
    public let agentID: String
    public let conversationID: String

    public init(agentID: String, conversationID: String = "") {
        self.agentID = agentID
        self.conversationID = conversationID
    }
}

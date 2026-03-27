/// An incremental chunk from a streaming LLM response.
public enum StreamChunk: Sendable {
    case delta(TextDelta)
    case toolCallDelta(ToolCallDelta)
    case usage(TokenUsage)
    case finished(FinishReason)
}

/// A text delta in a streaming response.
public struct TextDelta: Sendable {
    public let text: String

    public init(text: String) {
        self.text = text
    }
}

/// A tool call delta in a streaming response.
public struct ToolCallDelta: Sendable {
    public let toolCallID: String
    public let name: String?
    public let argumentsDelta: String

    public init(toolCallID: String, name: String? = nil, argumentsDelta: String) {
        self.toolCallID = toolCallID
        self.name = name
        self.argumentsDelta = argumentsDelta
    }
}

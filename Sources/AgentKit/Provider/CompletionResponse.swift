/// A provider-agnostic response from an LLM.
public struct CompletionResponse: Sendable {
    public var message: Message
    public var usage: TokenUsage
    public var finishReason: FinishReason
    public var model: String
    public var requestID: String

    public init(
        message: Message,
        usage: TokenUsage = TokenUsage(),
        finishReason: FinishReason = .stop,
        model: String = "",
        requestID: String = ""
    ) {
        self.message = message
        self.usage = usage
        self.finishReason = finishReason
        self.model = model
        self.requestID = requestID
    }
}

/// The reason the model stopped generating.
public enum FinishReason: String, Sendable, Codable, Hashable {
    case stop
    case toolUse = "tool_use"
    case maxTokens = "max_tokens"
    case contentFilter = "content_filter"
}

import Foundation

/// A provider-agnostic request to an LLM.
public struct CompletionRequest: Sendable {
    public var conversation: Conversation
    public var model: ModelID
    public var tools: [ToolDefinition]
    public var responseFormat: ResponseFormat
    public var temperature: Double?
    public var maxTokens: Int?
    public var stopSequences: [String]
    public var requestID: String
    public var cachePolicy: CachePolicy
    public var metadata: [String: String]

    public init(
        conversation: Conversation,
        model: ModelID,
        tools: [ToolDefinition] = [],
        responseFormat: ResponseFormat = .text,
        temperature: Double? = nil,
        maxTokens: Int? = nil,
        stopSequences: [String] = [],
        requestID: String = UUID().uuidString,
        cachePolicy: CachePolicy = .none,
        metadata: [String: String] = [:]
    ) {
        self.conversation = conversation
        self.model = model
        self.tools = tools
        self.responseFormat = responseFormat
        self.temperature = temperature
        self.maxTokens = maxTokens
        self.stopSequences = stopSequences
        self.requestID = requestID
        self.cachePolicy = cachePolicy
        self.metadata = metadata
    }
}

/// The expected format of the LLM response.
public enum ResponseFormat: Sendable, Hashable {
    case text
    case json
    case jsonSchema(JSONSchema)
}

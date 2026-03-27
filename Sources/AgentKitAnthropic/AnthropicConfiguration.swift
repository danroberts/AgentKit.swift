import AgentKit
import Foundation

/// Configuration for the Anthropic provider.
public struct AnthropicConfiguration: Sendable {
    public let apiKey: String
    public let defaultModel: String
    public let cheapModel: String
    public let enablePromptCaching: Bool
    public let enableBatchAPI: Bool

    public init(
        apiKey: String,
        defaultModel: String = "claude-sonnet-4-20250514",
        cheapModel: String = "claude-haiku-4-5-20251001",
        enablePromptCaching: Bool = true,
        enableBatchAPI: Bool = false
    ) {
        self.apiKey = apiKey
        self.defaultModel = defaultModel
        self.cheapModel = cheapModel
        self.enablePromptCaching = enablePromptCaching
        self.enableBatchAPI = enableBatchAPI
    }
}

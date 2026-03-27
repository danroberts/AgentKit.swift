import AgentKit
import Foundation

/// Configuration for the OpenAI provider.
public struct OpenAIConfiguration: Sendable {
    public let apiKey: String
    public let organizationID: String?
    public let defaultModel: String
    public let baseURL: String?

    public init(
        apiKey: String,
        organizationID: String? = nil,
        defaultModel: String = "gpt-4o",
        baseURL: String? = nil
    ) {
        self.apiKey = apiKey
        self.organizationID = organizationID
        self.defaultModel = defaultModel
        self.baseURL = baseURL
    }
}

import AgentKit
import Foundation

/// A simplified mock response for testing.
public enum MockResponse: Sendable {
    /// A simple text response.
    case text(String)

    /// A tool call response.
    case toolCall(name: String, arguments: String, id: String = UUID().uuidString)

    /// A JSON-encodable response (for TypedAgent testing).
    case json(any Codable & Sendable)

    /// A custom completion response.
    case raw(CompletionResponse)

    func toCompletionResponse() -> CompletionResponse {
        switch self {
        case .text(let text):
            return CompletionResponse(
                message: .assistant(text),
                usage: TokenUsage(inputTokens: 100, outputTokens: 50),
                finishReason: .stop,
                model: "mock-model"
            )
        case .toolCall(let name, let arguments, let id):
            let message = Message(
                role: .assistant,
                content: [.toolUse(ToolUseContent(id: id, name: name, argumentsJSON: arguments))]
            )
            return CompletionResponse(
                message: message,
                usage: TokenUsage(inputTokens: 100, outputTokens: 50),
                finishReason: .toolUse,
                model: "mock-model"
            )
        case .json(let value):
            let text: String
            if let data = try? JSONEncoder().encode(value) {
                text = String(data: data, encoding: .utf8) ?? "{}"
            } else {
                text = "{}"
            }
            return CompletionResponse(
                message: .assistant(text),
                usage: TokenUsage(inputTokens: 100, outputTokens: 50),
                finishReason: .stop,
                model: "mock-model"
            )
        case .raw(let response):
            return response
        }
    }
}

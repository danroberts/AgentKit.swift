import AgentKit
import Foundation

/// A configurable mock LLM provider for testing agent pipelines.
///
/// Usage:
/// ```swift
/// let mock = MockLLMProvider(responses: [
///     .text("Hello!"),
///     .toolCall(name: "search", arguments: #"{"q":"test"}"#),
///     .text("Found it."),
/// ])
///
/// // Or with a custom handler:
/// let mock = MockLLMProvider { request in
///     return .text("Dynamic response based on \(request.conversation.count) messages")
/// }
/// ```
public actor MockLLMProviderState {
    var responses: [MockResponse]
    var callIndex = 0
    public var recordedRequests: [CompletionRequest] = []

    init(responses: [MockResponse]) {
        self.responses = responses
    }

    func nextResponse(for request: CompletionRequest) throws -> CompletionResponse {
        recordedRequests.append(request)
        guard callIndex < responses.count else {
            throw MockLLMProviderError.noMoreResponses
        }
        let mockResponse = responses[callIndex]
        callIndex += 1
        return mockResponse.toCompletionResponse()
    }
}

public struct MockLLMProvider: LLMProvider, Sendable {
    private let state: MockLLMProviderState
    private let handler: (@Sendable (CompletionRequest) async throws -> CompletionResponse)?

    public var capabilities: Set<LLMCapability>
    public var isAvailable: Bool { true }

    /// Create a mock that returns responses in order.
    public init(
        responses: [MockResponse],
        capabilities: Set<LLMCapability> = [.streaming, .toolCalling, .structuredOutput]
    ) {
        self.state = MockLLMProviderState(responses: responses)
        self.handler = nil
        self.capabilities = capabilities
    }

    /// Create a mock with a custom handler.
    public init(
        capabilities: Set<LLMCapability> = [.streaming, .toolCalling, .structuredOutput],
        handler: @escaping @Sendable (CompletionRequest) async throws -> CompletionResponse
    ) {
        self.state = MockLLMProviderState(responses: [])
        self.handler = handler
        self.capabilities = capabilities
    }

    /// Create a mock that always throws an error.
    public init(error: any Error) {
        self.state = MockLLMProviderState(responses: [])
        self.handler = { _ in throw error }
        self.capabilities = []
    }

    public func complete(_ request: CompletionRequest) async throws -> CompletionResponse {
        if let handler {
            return try await handler(request)
        }
        return try await state.nextResponse(for: request)
    }

    public func stream(_ request: CompletionRequest) -> AsyncThrowingStream<StreamChunk, Error> {
        AsyncThrowingStream { continuation in
            Task {
                do {
                    let response = try await self.complete(request)
                    // Simulate streaming by breaking the response into chunks
                    let text = response.message.text
                    if !text.isEmpty {
                        for char in text {
                            continuation.yield(.delta(TextDelta(text: String(char))))
                        }
                    }
                    continuation.yield(.usage(response.usage))
                    continuation.yield(.finished(response.finishReason))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }

    /// Access recorded requests.
    public var recordedRequests: [CompletionRequest] {
        get async { await state.recordedRequests }
    }
}

public enum MockLLMProviderError: Error, Sendable {
    case noMoreResponses
}

import AgentKit
@preconcurrency import SwiftOpenAI
import Foundation

/// An `LLMProvider` implementation backed by OpenAI's API.
public struct OpenAIProvider: LLMProvider, Sendable {
    private let service: OpenAIService
    private let configuration: OpenAIConfiguration

    public var capabilities: Set<LLMCapability> {
        [.streaming, .toolCalling, .structuredOutput, .vision]
    }

    public var isAvailable: Bool { true }

    public init(configuration: OpenAIConfiguration) {
        self.configuration = configuration
        self.service = OpenAIServiceFactory.service(apiKey: configuration.apiKey)
    }

    public func complete(_ request: CompletionRequest) async throws -> CompletionResponse {
        let model = resolveModel(request.model)
        let messages = OpenAIMapper.toOpenAIMessages(request.conversation)
        let tools = OpenAIMapper.toOpenAITools(request.tools)

        let parameters = ChatCompletionParameters(
            messages: messages,
            model: .custom(model),
            tools: tools,
            maxTokens: request.maxTokens,
            temperature: request.temperature
        )

        do {
            let response = try await service.startChat(parameters: parameters)
            return OpenAIMapper.fromOpenAIResponse(response, requestID: request.requestID)
        } catch {
            throw AgentError.providerError(underlying: error, requestID: request.requestID)
        }
    }

    public func stream(_ request: CompletionRequest) -> AsyncThrowingStream<StreamChunk, Error> {
        AsyncThrowingStream { continuation in
            Task {
                let model = resolveModel(request.model)
                let messages = OpenAIMapper.toOpenAIMessages(request.conversation)
                let tools = OpenAIMapper.toOpenAITools(request.tools)

                let parameters = ChatCompletionParameters(
                    messages: messages,
                    model: .custom(model),
                    tools: tools,
                    maxTokens: request.maxTokens,
                    temperature: request.temperature
                )

                do {
                    let stream = try await service.startStreamedChat(parameters: parameters)
                    for try await chunk in stream {
                        if let mapped = OpenAIMapper.fromOpenAIStreamChunk(chunk) {
                            continuation.yield(mapped)
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: AgentError.providerError(
                        underlying: error, requestID: request.requestID
                    ))
                }
            }
        }
    }

    private func resolveModel(_ modelID: ModelID) -> String {
        if modelID.rawValue.isEmpty {
            return configuration.defaultModel
        }
        return modelID.rawValue
    }
}

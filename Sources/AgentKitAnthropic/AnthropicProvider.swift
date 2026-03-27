import AgentKit
@preconcurrency import SwiftAnthropic
import Foundation

/// An `LLMProvider` implementation backed by Anthropic's Claude API.
///
/// Usage:
/// ```swift
/// let provider = AnthropicProvider(configuration: AnthropicConfiguration(
///     apiKey: "sk-ant-...",
///     defaultModel: "claude-sonnet-4-20250514"
/// ))
/// ```
public struct AnthropicProvider: LLMProvider, Sendable {
    private let service: AnthropicService
    private let configuration: AnthropicConfiguration

    public var capabilities: Set<LLMCapability> {
        var caps: Set<LLMCapability> = [.streaming, .toolCalling, .vision, .structuredOutput]
        if configuration.enablePromptCaching { caps.insert(.promptCaching) }
        if configuration.enableBatchAPI { caps.insert(.batchAPI) }
        caps.insert(.extendedThinking)
        return caps
    }

    public var isAvailable: Bool { true }

    public init(configuration: AnthropicConfiguration) {
        self.configuration = configuration
        self.service = AnthropicServiceFactory.service(
            apiKey: configuration.apiKey,
            betaHeaders: nil
        )
    }

    public func complete(_ request: CompletionRequest) async throws -> CompletionResponse {
        let model = resolveModel(request.model)
        let messages = AnthropicMapper.toAnthropicMessages(request.conversation)
        let system = AnthropicMapper.toAnthropicSystem(
            request.conversation.systemPrompt,
            cachePolicy: request.cachePolicy
        )
        let tools = AnthropicMapper.toAnthropicTools(request.tools)

        let parameter = MessageParameter(
            model: .other(model),
            messages: messages,
            maxTokens: request.maxTokens ?? 4096,
            system: system,
            stopSequences: request.stopSequences.isEmpty ? nil : request.stopSequences,
            temperature: request.temperature,
            tools: tools
        )

        do {
            let response = try await service.createMessage(parameter)
            return AnthropicMapper.fromAnthropicResponse(response, requestID: request.requestID)
        } catch {
            throw AgentError.providerError(underlying: error, requestID: request.requestID)
        }
    }

    public func stream(_ request: CompletionRequest) -> AsyncThrowingStream<StreamChunk, Error> {
        AsyncThrowingStream { continuation in
            Task {
                let model = resolveModel(request.model)
                let messages = AnthropicMapper.toAnthropicMessages(request.conversation)
                let system = AnthropicMapper.toAnthropicSystem(
                    request.conversation.systemPrompt,
                    cachePolicy: request.cachePolicy
                )
                let tools = AnthropicMapper.toAnthropicTools(request.tools)

                let parameter = MessageParameter(
                    model: .other(model),
                    messages: messages,
                    maxTokens: request.maxTokens ?? 4096,
                    system: system,
                    stopSequences: request.stopSequences.isEmpty ? nil : request.stopSequences,
                    stream: true,
                    temperature: request.temperature,
                    tools: tools
                )

                do {
                    let stream = try await service.streamMessage(parameter)
                    for try await event in stream {
                        if let chunk = AnthropicMapper.fromAnthropicStreamEvent(event) {
                            continuation.yield(chunk)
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
        if modelID == .foundationModels || modelID.rawValue.isEmpty {
            return configuration.defaultModel
        }
        return modelID.rawValue
    }
}

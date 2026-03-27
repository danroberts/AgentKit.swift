import AgentKit
@preconcurrency import SwiftOpenAI
import Foundation

typealias AgentConversation = AgentKit.Conversation
typealias AgentMessage = AgentKit.Message
typealias OpenAIJSONSchema = SwiftOpenAI.JSONSchema

/// Maps between AgentKit types and SwiftOpenAI types.
enum OpenAIMapper {

    // MARK: - Request Mapping

    static func toOpenAIMessages(_ conversation: AgentConversation) -> [ChatCompletionParameters.Message] {
        var messages: [ChatCompletionParameters.Message] = []

        if let system = conversation.systemPrompt, !system.isEmpty {
            messages.append(.init(role: .system, content: .text(system)))
        }

        for message in conversation.messages {
            switch message.role {
            case .system:
                messages.append(.init(role: .system, content: .text(message.text)))
            case .user:
                messages.append(.init(role: .user, content: .text(message.text)))
            case .assistant:
                let toolCalls = extractToolCalls(from: message)
                if toolCalls.isEmpty {
                    messages.append(.init(role: .assistant, content: .text(message.text)))
                } else {
                    messages.append(.init(role: .assistant, content: .text(message.text), toolCalls: toolCalls))
                }
            case .tool:
                for block in message.content {
                    if case .toolResult(let result) = block {
                        messages.append(.init(role: .tool, content: .text(result.content), toolCallID: result.toolCallID))
                    }
                }
            }
        }

        return messages
    }

    private static func extractToolCalls(from message: AgentMessage) -> [ToolCall] {
        message.content.compactMap { block -> ToolCall? in
            guard case .toolUse(let tc) = block else { return nil }
            return ToolCall(
                id: tc.id,
                function: .init(arguments: tc.argumentsJSON, name: tc.name)
            )
        }
    }

    static func toOpenAITools(_ tools: [ToolDefinition]) -> [ChatCompletionParameters.Tool]? {
        guard !tools.isEmpty else { return nil }
        return tools.map { tool in
            let schema = toOpenAISchema(tool.inputSchema)
            return ChatCompletionParameters.Tool(
                function: .init(name: tool.name, strict: nil, description: tool.description, parameters: schema)
            )
        }
    }

    // MARK: - Response Mapping

    static func fromOpenAIResponse(_ response: ChatCompletionObject, requestID: String) -> CompletionResponse {
        let choice = response.choices?.first
        let chatMessage = choice?.message

        var contentBlocks: [ContentBlock] = []
        if let text = chatMessage?.content {
            contentBlocks.append(.text(text))
        }
        if let toolCalls = chatMessage?.toolCalls {
            for tc in toolCalls {
                contentBlocks.append(.toolUse(ToolUseContent(
                    id: tc.id ?? UUID().uuidString,
                    name: tc.function.name ?? "",
                    argumentsJSON: tc.function.arguments
                )))
            }
        }

        let message = AgentMessage(
            role: .assistant,
            content: contentBlocks,
            metadata: MessageMetadata(providerID: "openai", model: response.model)
        )

        let usage = fromOpenAIUsage(response.usage)
        let finishReason = fromOpenAIFinishReason(choice?.finishReason)

        return CompletionResponse(
            message: message,
            usage: usage,
            finishReason: finishReason,
            model: response.model ?? "",
            requestID: requestID
        )
    }

    static func fromOpenAIUsage(_ usage: ChatUsage?) -> TokenUsage {
        guard let usage else { return TokenUsage() }
        return TokenUsage(
            inputTokens: usage.promptTokens ?? 0,
            outputTokens: usage.completionTokens ?? 0,
            cachedInputTokens: usage.promptTokensDetails?.cachedTokens ?? 0
        )
    }

    static func fromOpenAIFinishReason(_ reason: IntOrStringValue?) -> FinishReason {
        guard let reason else { return .stop }
        let str: String
        switch reason {
        case .string(let s): str = s
        case .int(let i): str = String(i)
        }
        switch str {
        case "stop": return .stop
        case "tool_calls": return .toolUse
        case "length": return .maxTokens
        case "content_filter": return .contentFilter
        default: return .stop
        }
    }

    // MARK: - Stream Mapping

    static func fromOpenAIStreamChunk(_ chunk: ChatCompletionChunkObject) -> StreamChunk? {
        guard let choice = chunk.choices?.first else {
            if let usage = chunk.usage {
                return .usage(fromOpenAIUsage(usage))
            }
            return nil
        }

        let delta = choice.delta

        if let text = delta?.content, !text.isEmpty {
            return .delta(TextDelta(text: text))
        }

        if let toolCalls = delta?.toolCalls, let tc = toolCalls.first {
            return .toolCallDelta(ToolCallDelta(
                toolCallID: tc.id ?? "",
                name: tc.function.name,
                argumentsDelta: tc.function.arguments
            ))
        }

        if let reason = choice.finishReason {
            return .finished(fromOpenAIFinishReason(reason))
        }

        return nil
    }

    // MARK: - Schema Mapping

    static func toOpenAISchema(_ schema: AgentKit.JSONSchema) -> OpenAIJSONSchema {
        switch schema {
        case .string(let desc):
            return .init(type: .string, description: desc)
        case .number(let desc):
            return .init(type: .number, description: desc)
        case .integer(let desc):
            return .init(type: .integer, description: desc)
        case .boolean(let desc):
            return .init(type: .boolean, description: desc)
        case .object(let properties, let required, let desc):
            let props = properties.mapValues { toOpenAISchema($0) }
            return .init(type: .object, description: desc, properties: props, required: required)
        case .array(let items, let desc):
            return .init(type: .array, description: desc, items: toOpenAISchema(items))
        case .enumeration(let values, let desc):
            return .init(type: .string, description: desc, enum: values)
        case .nullable(let inner):
            return toOpenAISchema(inner)
        }
    }
}

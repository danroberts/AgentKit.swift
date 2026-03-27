import AgentKit
import SwiftAnthropic
import Foundation

// Disambiguate JSONSchema between AgentKit and SwiftAnthropic
typealias AgentJSONSchema = AgentKit.JSONSchema
typealias AnthropicJSONSchema = SwiftAnthropic.JSONSchema

/// Maps between AgentKit types and SwiftAnthropic types.
enum AnthropicMapper {

    // MARK: - Request Mapping

    static func toAnthropicMessages(_ conversation: Conversation) -> [MessageParameter.Message] {
        conversation.messages.compactMap { message -> MessageParameter.Message? in
            switch message.role {
            case .system:
                return nil // System prompt handled separately
            case .user:
                let content = toAnthropicContent(message.content)
                return MessageParameter.Message(role: .user, content: content)
            case .assistant:
                let content = toAnthropicContent(message.content)
                return MessageParameter.Message(role: .assistant, content: content)
            case .tool:
                // Tool results are sent as user messages with tool_result content
                let content = toAnthropicContent(message.content)
                return MessageParameter.Message(role: .user, content: content)
            }
        }
    }

    static func toAnthropicContent(_ blocks: [ContentBlock]) -> MessageParameter.Message.Content {
        let objects: [MessageParameter.Message.Content.ContentObject] = blocks.compactMap { block in
            switch block {
            case .text(let text):
                return .text(text)
            case .toolUse(let toolUse):
                // Convert JSON string to DynamicContent input
                let input = jsonStringToInput(toolUse.argumentsJSON)
                return .toolUse(toolUse.id, toolUse.name, input)
            case .toolResult(let result):
                return .toolResult(result.toolCallID, result.content, result.isError ? true : nil, nil)
            case .image(let img):
                switch img.source {
                case .base64(let data):
                    return .image(MessageParameter.Message.Content.ImageSource(
                        type: .base64,
                        mediaType: .init(rawValue: img.mediaType ?? "image/png") ?? .png,
                        data: data
                    ))
                case .url:
                    return .text("[Image URL not supported by Anthropic API directly]")
                }
            }
        }
        return .list(objects)
    }

    static func toAnthropicSystem(_ prompt: String?, cachePolicy: CachePolicy) -> MessageParameter.System? {
        guard let prompt, !prompt.isEmpty else { return nil }
        switch cachePolicy {
        case .none:
            return .text(prompt)
        case .cacheSystemPrompt:
            return .list([.init(type: .text, text: prompt, cacheControl: .init(type: .ephemeral))])
        }
    }

    static func toAnthropicTools(_ tools: [ToolDefinition]) -> [MessageParameter.Tool]? {
        guard !tools.isEmpty else { return nil }
        return tools.map { tool in
            let schema = toAnthropicSchema(tool.inputSchema)
            return .function(name: tool.name, description: tool.description, inputSchema: schema)
        }
    }

    // MARK: - Response Mapping

    static func fromAnthropicResponse(_ response: MessageResponse, requestID: String) -> CompletionResponse {
        let contentBlocks = fromAnthropicContent(response.content)
        let message = Message(
            role: .assistant,
            content: contentBlocks,
            metadata: MessageMetadata(
                providerID: "anthropic",
                model: response.model
            )
        )

        let usage = fromAnthropicUsage(response.usage)
        let finishReason = fromAnthropicStopReason(response.stopReason)

        return CompletionResponse(
            message: message,
            usage: usage,
            finishReason: finishReason,
            model: response.model ?? "",
            requestID: requestID
        )
    }

    static func fromAnthropicContent(_ content: [MessageResponse.Content]) -> [ContentBlock] {
        content.compactMap { item -> ContentBlock? in
            switch item {
            case .text(let text, _):
                return .text(text)
            case .toolUse(let toolUse):
                let argsJSON = inputToJSONString(toolUse.input)
                return .toolUse(ToolUseContent(
                    id: toolUse.id,
                    name: toolUse.name,
                    argumentsJSON: argsJSON
                ))
            default:
                return nil
            }
        }
    }

    static func fromAnthropicUsage(_ usage: MessageResponse.Usage) -> TokenUsage {
        TokenUsage(
            inputTokens: usage.inputTokens ?? 0,
            outputTokens: usage.outputTokens,
            cachedInputTokens: usage.cacheReadInputTokens ?? 0
        )
    }

    static func fromAnthropicStopReason(_ reason: String?) -> FinishReason {
        switch reason {
        case "end_turn", "stop_sequence": return .stop
        case "tool_use": return .toolUse
        case "max_tokens": return .maxTokens
        default: return .stop
        }
    }

    // MARK: - Stream Mapping

    static func fromAnthropicStreamEvent(_ event: MessageStreamResponse) -> StreamChunk? {
        guard let streamEvent = event.streamEvent else { return nil }

        switch streamEvent {
        case .contentBlockDelta:
            if let delta = event.delta {
                if let text = delta.text {
                    return .delta(TextDelta(text: text))
                }
                if let partialJson = delta.partialJson {
                    // Tool use argument streaming
                    let blockId = event.contentBlock?.id ?? ""
                    let name = event.contentBlock?.name
                    return .toolCallDelta(ToolCallDelta(
                        toolCallID: blockId,
                        name: name,
                        argumentsDelta: partialJson
                    ))
                }
            }
        case .messageDelta:
            if let usage = event.usage {
                return .usage(TokenUsage(
                    inputTokens: usage.inputTokens ?? 0,
                    outputTokens: usage.outputTokens
                ))
            }
            if let stopReason = event.delta?.stopReason {
                return .finished(fromAnthropicStopReason(stopReason))
            }
        case .messageStop:
            return .finished(.stop)
        default:
            break
        }
        return nil
    }

    // MARK: - Schema Mapping

    static func toAnthropicSchema(_ schema: AgentJSONSchema) -> AnthropicJSONSchema {
        switch schema {
        case .string:
            return AnthropicJSONSchema(type: .string)
        case .number:
            return AnthropicJSONSchema(type: .number)
        case .integer:
            return AnthropicJSONSchema(type: .integer)
        case .boolean:
            return AnthropicJSONSchema(type: .boolean)
        case .array(_, _):
            return AnthropicJSONSchema(type: .array)
        case .object(let properties, let required, _):
            let props = properties.mapValues { toAnthropicProperty($0) }
            return AnthropicJSONSchema(
                type: .object,
                properties: props.isEmpty ? nil : props,
                required: required.isEmpty ? nil : required
            )
        case .enumeration(let values, _):
            return AnthropicJSONSchema(type: .string, enumValues: values)
        case .nullable(let inner):
            return toAnthropicSchema(inner)
        }
    }

    static func toAnthropicProperty(_ schema: AgentJSONSchema) -> AnthropicJSONSchema.Property {
        switch schema {
        case .string(let desc):
            return .init(type: .string, description: desc)
        case .number(let desc):
            return .init(type: .number, description: desc)
        case .integer(let desc):
            return .init(type: .integer, description: desc)
        case .boolean(let desc):
            return .init(type: .boolean, description: desc)
        case .array(let items, let desc):
            let itemsObj = toAnthropicItems(items)
            return .init(type: .array, description: desc, items: itemsObj)
        case .object(_, _, let desc):
            return .init(type: .object, description: desc)
        case .enumeration(let values, let desc):
            return .init(type: .string, description: desc, enumValues: values)
        case .nullable(let inner):
            return toAnthropicProperty(inner)
        }
    }

    static func toAnthropicItems(_ schema: AgentJSONSchema) -> AnthropicJSONSchema.Items {
        switch schema {
        case .string:
            return .init(type: .string)
        case .number:
            return .init(type: .number)
        case .integer:
            return .init(type: .integer)
        case .boolean:
            return .init(type: .boolean)
        case .enumeration(let values, _):
            return .init(type: .string, enumValues: values)
        default:
            return .init(type: .object)
        }
    }

    // MARK: - JSON Helpers

    private static func jsonStringToInput(_ jsonString: String) -> MessageResponse.Content.Input {
        guard let data = jsonString.data(using: .utf8),
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return [:]
        }
        return dict.mapValues { dynamicContentFromAny($0) }
    }

    private static func dynamicContentFromAny(_ value: Any) -> MessageResponse.Content.DynamicContent {
        switch value {
        case let s as String: return .string(s)
        case let i as Int: return .integer(i)
        case let d as Double: return .double(d)
        case let b as Bool: return .bool(b)
        case let arr as [Any]: return .array(arr.map { dynamicContentFromAny($0) })
        case let dict as [String: Any]: return .dictionary(dict.mapValues { dynamicContentFromAny($0) })
        default: return .null
        }
    }

    static func inputToJSONString(_ input: MessageResponse.Content.Input) -> String {
        let dict = input.mapValues { anyFromDynamicContent($0) }
        guard let data = try? JSONSerialization.data(withJSONObject: dict),
              let str = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return str
    }

    private static func anyFromDynamicContent(_ dc: MessageResponse.Content.DynamicContent) -> Any {
        switch dc {
        case .string(let s): return s
        case .integer(let i): return i
        case .double(let d): return d
        case .bool(let b): return b
        case .null: return NSNull()
        case .array(let arr): return arr.map { anyFromDynamicContent($0) }
        case .dictionary(let dict): return dict.mapValues { anyFromDynamicContent($0) }
        }
    }
}

import Foundation

/// A single message in an LLM conversation.
public struct Message: Sendable, Codable, Identifiable, Equatable {
    public let id: String
    public var role: Role
    public var content: [ContentBlock]
    public var metadata: MessageMetadata

    public init(
        id: String = UUID().uuidString,
        role: Role,
        content: [ContentBlock],
        metadata: MessageMetadata = MessageMetadata()
    ) {
        self.id = id
        self.role = role
        self.content = content
        self.metadata = metadata
    }

    public enum Role: String, Sendable, Codable, Equatable {
        case system
        case user
        case assistant
        case tool
    }
}

// MARK: - Convenience Initializers

extension Message {
    /// Create a simple text message.
    public static func user(_ text: String) -> Message {
        Message(role: .user, content: [.text(text)])
    }

    public static func assistant(_ text: String) -> Message {
        Message(role: .assistant, content: [.text(text)])
    }

    public static func system(_ text: String) -> Message {
        Message(role: .system, content: [.text(text)])
    }

    public static func toolResult(toolCallID: String, content: String) -> Message {
        Message(role: .tool, content: [.toolResult(ToolResultContent(toolCallID: toolCallID, content: content))])
    }

    /// Extract all text content concatenated.
    public var text: String {
        content.compactMap { block in
            if case .text(let t) = block { return t }
            return nil
        }.joined()
    }
}

// MARK: - Content Blocks

/// A block of content within a message.
public enum ContentBlock: Sendable, Codable, Equatable {
    case text(String)
    case image(ImageContent)
    case toolUse(ToolUseContent)
    case toolResult(ToolResultContent)
}

/// Image content for vision-capable models.
public struct ImageContent: Sendable, Codable, Equatable {
    public let source: Source
    public let mediaType: String?

    public init(source: Source, mediaType: String? = nil) {
        self.source = source
        self.mediaType = mediaType
    }

    public enum Source: Sendable, Codable, Equatable {
        case base64(String)
        case url(String)
    }
}

/// A tool use request from the model.
public struct ToolUseContent: Sendable, Codable, Equatable {
    public let id: String
    public let name: String
    public let argumentsJSON: String

    public init(id: String, name: String, argumentsJSON: String) {
        self.id = id
        self.name = name
        self.argumentsJSON = argumentsJSON
    }
}

/// The result of a tool call, sent back to the model.
public struct ToolResultContent: Sendable, Codable, Equatable {
    public let toolCallID: String
    public let content: String
    public let isError: Bool

    public init(toolCallID: String, content: String, isError: Bool = false) {
        self.toolCallID = toolCallID
        self.content = content
        self.isError = isError
    }
}

/// Metadata attached to a message.
public struct MessageMetadata: Sendable, Codable, Equatable {
    public var timestamp: Date
    public var providerID: String?
    public var model: String?
    public var custom: [String: JSONValue]

    public init(
        timestamp: Date = Date(),
        providerID: String? = nil,
        model: String? = nil,
        custom: [String: JSONValue] = [:]
    ) {
        self.timestamp = timestamp
        self.providerID = providerID
        self.model = model
        self.custom = custom
    }
}

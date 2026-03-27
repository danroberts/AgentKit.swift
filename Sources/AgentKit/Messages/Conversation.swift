import Foundation

/// An ordered sequence of messages forming a conversation with an LLM.
public struct Conversation: Sendable, Codable, Equatable {
    public var messages: [Message]
    public var systemPrompt: String?

    public init(messages: [Message] = [], systemPrompt: String? = nil) {
        self.messages = messages
        self.systemPrompt = systemPrompt
    }

    /// Append a message to the conversation.
    public mutating func append(_ message: Message) {
        messages.append(message)
    }

    /// Append a simple user text message.
    public mutating func appendUser(_ text: String) {
        append(.user(text))
    }

    /// Append a simple assistant text message.
    public mutating func appendAssistant(_ text: String) {
        append(.assistant(text))
    }

    /// Returns the last N messages (keeping system prompt).
    public func tail(_ count: Int) -> Conversation {
        let trimmed = Array(messages.suffix(count))
        return Conversation(messages: trimmed, systemPrompt: systemPrompt)
    }

    /// The number of messages in the conversation.
    public var count: Int { messages.count }

    /// Whether the conversation has no messages.
    public var isEmpty: Bool { messages.isEmpty }
}

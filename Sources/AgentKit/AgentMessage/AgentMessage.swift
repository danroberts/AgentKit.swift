import Foundation

/// Protocol for typed messages exchanged between agents.
///
/// Each conforming type represents a specific message payload that flows
/// through the inter-agent message store. Messages are routed by channel
/// and support priority ordering and expiration.
///
/// Example:
/// ```swift
/// struct MusicRecommendation: AgentMessage {
///     let title: String
///     let artist: String
///     static let channel = "music_recommendations"
///     var priority: MessagePriority = .normal
///     var expiresAt: Date? = nil
/// }
/// ```
public protocol AgentMessage: Sendable, Codable, Identifiable where ID == UUID {
    /// The channel name for routing this message type.
    static var channel: String { get }

    /// Unique identifier for this message instance.
    var id: UUID { get }

    /// Priority level for processing order.
    var priority: MessagePriority { get }

    /// Optional expiration date. Expired messages are ignored by queries.
    var expiresAt: Date? { get }
}

/// Priority levels for agent messages.
public enum MessagePriority: Int, Sendable, Codable, Comparable, Hashable {
    case low = 0
    case normal = 1
    case high = 2
    case critical = 3

    public static func < (lhs: MessagePriority, rhs: MessagePriority) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

/// Processing status of a message in the store.
public enum MessageStatus: String, Sendable, Codable, Hashable {
    case pending
    case scheduled
    case consumed
    case expired
    case failed
}

/// Predicates for querying the message store.
public enum MessageQuery: Sendable {
    case all
    case status(MessageStatus)
    case hasUserFeedback
    case isActive
    case custom(String)
}

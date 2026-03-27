import Foundation

/// Protocol for persisting and querying typed inter-agent messages.
///
/// The message store is the backbone of inter-agent communication.
/// Agents publish messages that other agents consume. Each message type
/// is routed by its `channel` property.
public protocol MessageStore: Sendable {
    /// Publish a typed message to the store.
    func publish<M: AgentMessage>(_ message: M) async throws

    /// Query messages of a given type matching a predicate.
    func messages<M: AgentMessage>(
        _ type: M.Type,
        where query: MessageQuery,
        limit: Int
    ) async throws -> [M]

    /// Count messages matching a predicate.
    func messageCount<M: AgentMessage>(
        _ type: M.Type,
        where query: MessageQuery
    ) async throws -> Int

    /// Update the status of all messages matching a from-status.
    func updateStatus<M: AgentMessage>(
        _ type: M.Type,
        from: MessageStatus,
        to: MessageStatus
    ) async throws

    /// Expire messages older than a duration.
    func expireMessages<M: AgentMessage>(
        _ type: M.Type,
        olderThan duration: Duration
    ) async throws
}

// Default limit parameter
extension MessageStore {
    public func messages<M: AgentMessage>(
        _ type: M.Type,
        where query: MessageQuery = .all
    ) async throws -> [M] {
        try await messages(type, where: query, limit: .max)
    }
}

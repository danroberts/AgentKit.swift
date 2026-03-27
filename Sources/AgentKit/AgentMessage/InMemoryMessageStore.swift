import Foundation

/// An in-memory implementation of `MessageStore` for testing and simple use cases.
public actor InMemoryMessageStore: MessageStore {
    private var entries: [StoredEntry] = []

    public init() {}

    private struct StoredEntry: Sendable {
        let channel: String
        let id: UUID
        let data: Data
        let priority: MessagePriority
        let expiresAt: Date?
        var status: MessageStatus
        let createdAt: Date
    }

    public func publish<M: AgentMessage>(_ message: M) async throws {
        let data = try JSONEncoder().encode(message)
        let entry = StoredEntry(
            channel: M.channel,
            id: message.id,
            data: data,
            priority: message.priority,
            expiresAt: message.expiresAt,
            status: .pending,
            createdAt: Date()
        )
        entries.append(entry)
    }

    public func messages<M: AgentMessage>(
        _ type: M.Type,
        where query: MessageQuery,
        limit: Int
    ) async throws -> [M] {
        let decoder = JSONDecoder()
        let now = Date()
        let matching = entries
            .filter { $0.channel == M.channel }
            .filter { entry in
                if let expires = entry.expiresAt, expires < now { return false }
                return matchesQuery(entry, query: query)
            }
            .sorted { $0.priority > $1.priority }
            .prefix(limit)

        return try matching.map { try decoder.decode(M.self, from: $0.data) }
    }

    public func messageCount<M: AgentMessage>(
        _ type: M.Type,
        where query: MessageQuery
    ) async throws -> Int {
        let now = Date()
        return entries
            .filter { $0.channel == M.channel }
            .filter { entry in
                if let expires = entry.expiresAt, expires < now { return false }
                return matchesQuery(entry, query: query)
            }
            .count
    }

    public func updateStatus<M: AgentMessage>(
        _ type: M.Type,
        from: MessageStatus,
        to: MessageStatus
    ) async throws {
        for i in entries.indices {
            if entries[i].channel == M.channel && entries[i].status == from {
                entries[i].status = to
            }
        }
    }

    public func expireMessages<M: AgentMessage>(
        _ type: M.Type,
        olderThan duration: Duration
    ) async throws {
        let cutoff = Date().addingTimeInterval(-Double(duration.components.seconds))
        for i in entries.indices {
            if entries[i].channel == M.channel && entries[i].createdAt < cutoff {
                entries[i].status = .expired
            }
        }
    }

    private func matchesQuery(_ entry: StoredEntry, query: MessageQuery) -> Bool {
        switch query {
        case .all: return true
        case .status(let s): return entry.status == s
        case .isActive: return entry.status == .pending || entry.status == .scheduled
        case .hasUserFeedback: return false  // Not supported in-memory
        case .custom: return true  // Not supported in-memory
        }
    }
}

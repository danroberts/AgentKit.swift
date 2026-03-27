import Foundation
import GRDB
import AgentKit

/// A `MessageStore` implementation backed by GRDB.
public struct GRDBMessageStore: MessageStore, Sendable {
    private let dbPool: DatabasePool

    public init(dbPool: DatabasePool) {
        self.dbPool = dbPool
    }

    public init(databaseManager: DatabaseManager) {
        self.dbPool = databaseManager.dbPool
    }

    public func publish<M: AgentMessage>(_ message: M) async throws {
        let payload = try JSONEncoder().encode(message)
        let record = AgentMessageRecord(
            id: message.id.uuidString,
            channel: M.channel,
            status: MessageStatus.pending.rawValue,
            priority: message.priority.rawValue,
            payload: payload,
            expiresAt: message.expiresAt,
            createdAt: Date()
        )
        try await dbPool.write { db in
            try record.insert(db)
        }
    }

    public func messages<M: AgentMessage>(
        _ type: M.Type,
        where query: MessageQuery,
        limit: Int
    ) async throws -> [M] {
        let records = try await dbPool.read { db -> [AgentMessageRecord] in
            var request = AgentMessageRecord
                .filter(Column("channel") == M.channel)

            request = applyQuery(request, query: query)

            return try request
                .order(Column("priority").desc, Column("createdAt").asc)
                .limit(limit)
                .fetchAll(db)
        }

        let decoder = JSONDecoder()
        return try records.compactMap { record in
            try decoder.decode(M.self, from: record.payload)
        }
    }

    public func messageCount<M: AgentMessage>(
        _ type: M.Type,
        where query: MessageQuery
    ) async throws -> Int {
        try await dbPool.read { db -> Int in
            var request = AgentMessageRecord
                .filter(Column("channel") == M.channel)

            request = applyQuery(request, query: query)
            return try request.fetchCount(db)
        }
    }

    public func updateStatus<M: AgentMessage>(
        _ type: M.Type,
        from: MessageStatus,
        to: MessageStatus
    ) async throws {
        try await dbPool.write { db in
            try db.execute(
                sql: "UPDATE agentMessage SET status = ? WHERE channel = ? AND status = ?",
                arguments: [to.rawValue, M.channel, from.rawValue]
            )
        }
    }

    public func expireMessages<M: AgentMessage>(
        _ type: M.Type,
        olderThan duration: Duration
    ) async throws {
        let cutoff = Date().addingTimeInterval(-Double(duration.components.seconds))
        try await dbPool.write { db in
            try db.execute(
                sql: "UPDATE agentMessage SET status = ? WHERE channel = ? AND createdAt < ?",
                arguments: [MessageStatus.expired.rawValue, M.channel, cutoff]
            )
        }
    }

    // MARK: - Private

    private func applyQuery(
        _ request: QueryInterfaceRequest<AgentMessageRecord>,
        query: MessageQuery
    ) -> QueryInterfaceRequest<AgentMessageRecord> {
        switch query {
        case .all:
            return request
        case .status(let status):
            return request.filter(Column("status") == status.rawValue)
        case .isActive:
            return request.filter(
                Column("status") == MessageStatus.pending.rawValue
                || Column("status") == MessageStatus.scheduled.rawValue
            )
        case .hasUserFeedback:
            // Custom query — filter by a convention (e.g., channel suffix)
            return request
        case .custom(let sql):
            return request.filter(sql: sql)
        }
    }
}

import Foundation
import GRDB
import AgentKit

/// A `CheckpointStore` implementation backed by GRDB.
public struct GRDBCheckpointStore: CheckpointStore, Sendable {
    private let dbPool: DatabasePool

    public init(dbPool: DatabasePool) {
        self.dbPool = dbPool
    }

    public init(databaseManager: DatabaseManager) {
        self.dbPool = databaseManager.dbPool
    }

    public func save(_ checkpoint: Checkpoint) async throws {
        let encoder = JSONEncoder()
        let conversationData = try encoder.encode(checkpoint.conversation)
        let metadataData = try encoder.encode(checkpoint.metadata)

        let record = CheckpointRecord(
            id: checkpoint.id,
            agentID: checkpoint.agentID,
            conversationData: conversationData,
            stepIndex: checkpoint.stepIndex,
            metadata: metadataData,
            createdAt: checkpoint.createdAt
        )

        try await dbPool.write { db in
            try record.save(db)
        }
    }

    public func load(id: String) async throws -> Checkpoint? {
        let record = try await dbPool.read { db in
            try CheckpointRecord.fetchOne(db, key: id)
        }
        return try record.map { try toCheckpoint($0) }
    }

    public func latest(forAgent agentID: String) async throws -> Checkpoint? {
        let record = try await dbPool.read { db in
            try CheckpointRecord
                .filter(Column("agentID") == agentID)
                .order(Column("createdAt").desc)
                .fetchOne(db)
        }
        return try record.map { try toCheckpoint($0) }
    }

    public func delete(id: String) async throws {
        try await dbPool.write { db in
            _ = try CheckpointRecord.deleteOne(db, key: id)
        }
    }

    // MARK: - Private

    private func toCheckpoint(_ record: CheckpointRecord) throws -> Checkpoint {
        let decoder = JSONDecoder()
        let conversation = try decoder.decode(Conversation.self, from: record.conversationData)
        let metadata = try decoder.decode([String: String].self, from: record.metadata)

        return Checkpoint(
            id: record.id,
            agentID: record.agentID,
            conversation: conversation,
            stepIndex: record.stepIndex,
            metadata: metadata,
            createdAt: record.createdAt
        )
    }
}

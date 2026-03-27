import Foundation
import GRDB
import AgentKit

/// A `MemoryStore` implementation backed by GRDB.
public struct GRDBMemoryStore: MemoryStore, Sendable {
    private let dbPool: DatabasePool

    public init(dbPool: DatabasePool) {
        self.dbPool = dbPool
    }

    public init(databaseManager: DatabaseManager) {
        self.dbPool = databaseManager.dbPool
    }

    public func retrieve(
        tags: [String],
        limit: Int,
        strategy: RetrievalStrategy
    ) async throws -> [RetrievedMemory] {
        let records = try await dbPool.read { db -> [MemoryRecord] in
            // Fetch non-core memories, ordered by importance and recency
            try MemoryRecord
                .filter(Column("isCore") == false)
                .order(Column("importance").desc, Column("createdAt").desc)
                .limit(limit * 3)  // Over-fetch for tag filtering
                .fetchAll(db)
        }

        // Filter by tags and score
        let weights = extractWeights(from: strategy)
        let now = Date()

        var scored: [(RetrievedMemory, Double)] = []
        for record in records {
            let recordTags = decodeTags(record.tags)
            let tagOverlap = tags.isEmpty ? 1.0 : Double(Set(recordTags).intersection(tags).count) / max(Double(tags.count), 1.0)

            let age = now.timeIntervalSince(record.createdAt)
            let recencyScore = max(0, 1.0 - (age / (7 * 24 * 3600)))  // Decay over a week

            let score = weights.relevance * tagOverlap
                + weights.recency * recencyScore
                + weights.importance * record.importance

            if tags.isEmpty || tagOverlap > 0 {
                let memory = RetrievedMemory(
                    content: record.content,
                    importance: record.importance,
                    tags: recordTags
                )
                scored.append((memory, score))
            }
        }

        return scored
            .sorted { $0.1 > $1.1 }
            .prefix(limit)
            .map(\.0)
    }

    public func record(_ memory: EpisodicMemory) async throws {
        let tagsJSON = try JSONEncoder().encode(memory.tags)
        let record = MemoryRecord(
            id: nil,
            agentID: nil,
            content: memory.content,
            importance: memory.importance,
            tags: String(data: tagsJSON, encoding: .utf8) ?? "[]",
            isCore: false,
            createdAt: Date()
        )
        try await dbPool.write { db in
            try record.insert(db)
        }
    }

    public func coreMemory(for agentID: String) async throws -> String {
        let records = try await dbPool.read { db in
            try MemoryRecord
                .filter(Column("isCore") == true)
                .filter(Column("agentID") == agentID)
                .order(Column("createdAt").desc)
                .fetchAll(db)
        }
        return records.map(\.content).joined(separator: "\n")
    }

    /// Store a core memory for an agent.
    public func setCoreMemory(for agentID: String, content: String) async throws {
        let record = MemoryRecord(
            id: nil,
            agentID: agentID,
            content: content,
            importance: 1.0,
            tags: "[]",
            isCore: true,
            createdAt: Date()
        )
        try await dbPool.write { db in
            try record.insert(db)
        }
    }

    // MARK: - Private

    private func decodeTags(_ json: String) -> [String] {
        guard let data = json.data(using: .utf8),
              let tags = try? JSONDecoder().decode([String].self, from: data) else {
            return []
        }
        return tags
    }

    private func extractWeights(from strategy: RetrievalStrategy) -> (recency: Double, relevance: Double, importance: Double) {
        switch strategy {
        case .tagAndRecency(let recency, let relevance, let importance):
            return (recency, relevance, importance)
        }
    }
}

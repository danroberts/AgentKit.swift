import Foundation

/// An in-memory implementation of `MemoryStore` for testing and development.
public actor InMemoryMemoryStore: MemoryStore {
    private var memories: [StoredMemory] = []
    private var coreMemories: [String: String] = [:]

    public init() {}

    private struct StoredMemory: Sendable {
        let content: String
        let importance: Double
        let tags: [String]
        let createdAt: Date
    }

    public func retrieve(
        tags: [String],
        limit: Int,
        strategy: RetrievalStrategy
    ) async throws -> [RetrievedMemory] {
        let tagSet = Set(tags)
        let scored = memories.map { mem -> (StoredMemory, Double) in
            let tagOverlap = Double(Set(mem.tags).intersection(tagSet).count) / max(Double(tagSet.count), 1)
            let recency = 1.0 / (1.0 + Date().timeIntervalSince(mem.createdAt) / 3600)
            let score: Double
            switch strategy {
            case .tagAndRecency(let rw, let rlv, let iw):
                score = rw * recency + rlv * tagOverlap + iw * mem.importance
            }
            return (mem, score)
        }
        .sorted { $0.1 > $1.1 }
        .prefix(limit)

        return scored.map { RetrievedMemory(content: $0.0.content, importance: $0.0.importance, tags: $0.0.tags) }
    }

    public func record(_ memory: EpisodicMemory) async throws {
        memories.append(StoredMemory(
            content: memory.content,
            importance: memory.importance,
            tags: memory.tags,
            createdAt: Date()
        ))
    }

    public func coreMemory(for agentID: String) async throws -> String {
        coreMemories[agentID] ?? ""
    }

    /// Set core memory for an agent (for testing).
    public func setCoreMemory(_ text: String, for agentID: String) {
        coreMemories[agentID] = text
    }
}

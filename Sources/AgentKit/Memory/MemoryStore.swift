/// Protocol for persisting and retrieving agent memories.
public protocol MemoryStore: Sendable {
    /// Retrieve memories matching tags, scored by the given strategy.
    func retrieve(
        tags: [String],
        limit: Int,
        strategy: RetrievalStrategy
    ) async throws -> [RetrievedMemory]

    /// Record a new episodic memory.
    func record(_ memory: EpisodicMemory) async throws

    /// Get the core memory text for a specific agent.
    func coreMemory(for agentID: String) async throws -> String
}

/// A memory retrieved from the store.
public struct RetrievedMemory: Sendable, Codable {
    public let content: String
    public let importance: Double
    public let tags: [String]

    public init(content: String, importance: Double = 1.0, tags: [String] = []) {
        self.content = content
        self.importance = importance
        self.tags = tags
    }
}

/// An episodic memory to be recorded.
public struct EpisodicMemory: Sendable, Codable {
    public let content: String
    public let importance: Double
    public let tags: [String]

    public init(content: String, importance: Double = 1.0, tags: [String] = []) {
        self.content = content
        self.importance = importance
        self.tags = tags
    }
}

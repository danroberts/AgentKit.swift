/// Configuration for an agent's memory system.
public struct MemoryConfig: Sendable {
    /// Maximum token budget for core memory in the prompt.
    public let coreMemoryTokenBudget: Int
    /// Maximum token budget for retrieved memories in the prompt.
    public let retrievalTokenBudget: Int
    /// Strategy for retrieving relevant memories.
    public let retrievalStrategy: RetrievalStrategy
    /// Policy for consolidating memories after a session.
    public let consolidation: ConsolidationPolicy

    public init(
        coreMemoryTokenBudget: Int = 500,
        retrievalTokenBudget: Int = 800,
        retrievalStrategy: RetrievalStrategy = .tagAndRecency(
            recencyWeight: 0.3, relevanceWeight: 0.4, importanceWeight: 0.3
        ),
        consolidation: ConsolidationPolicy = .none
    ) {
        self.coreMemoryTokenBudget = coreMemoryTokenBudget
        self.retrievalTokenBudget = retrievalTokenBudget
        self.retrievalStrategy = retrievalStrategy
        self.consolidation = consolidation
    }
}

/// Strategy for retrieving memories from the store.
public enum RetrievalStrategy: Sendable {
    /// Weighted combination of tag match, recency, and importance.
    case tagAndRecency(recencyWeight: Double, relevanceWeight: Double, importanceWeight: Double)
}

/// Policy for consolidating memories after a session ends.
public enum ConsolidationPolicy: Sendable {
    /// No consolidation.
    case none
    /// Summarize memories after each session using the specified model tier.
    case afterSession(summarizeWith: ModelPreference)
}

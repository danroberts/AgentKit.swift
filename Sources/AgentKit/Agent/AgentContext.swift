import Foundation

/// The runtime context passed to agents during execution.
///
/// Provides access to the LLM provider, message store, memory, session state,
/// and accumulated metrics. The runner creates and manages the context.
public actor AgentContext {
    /// The LLM provider for this execution.
    public let provider: any LLMProvider

    /// The message store for inter-agent communication.
    public let messageStore: any MessageStore

    /// The checkpoint store for persistence.
    public let checkpointStore: (any CheckpointStore)?

    /// The memory store for agent memory retrieval.
    public let memoryStore: (any MemoryStore)?

    /// Accumulated metrics for this execution run.
    public private(set) var metrics: RunMetrics

    /// Arbitrary session state, keyed by type name.
    private var sessionState: [String: any Sendable] = [:]

    /// Typed input set by the pipeline for progressive execution.
    private var _currentInput: (any Sendable)?

    public init(
        provider: any LLMProvider,
        messageStore: any MessageStore = InMemoryMessageStore(),
        checkpointStore: (any CheckpointStore)? = nil,
        memoryStore: (any MemoryStore)? = nil
    ) {
        self.provider = provider
        self.messageStore = messageStore
        self.checkpointStore = checkpointStore
        self.memoryStore = memoryStore
        self.metrics = RunMetrics()
    }

    // MARK: - Message Store Delegation

    /// Query messages of a given type.
    public func messages<M: AgentMessage>(
        _ type: M.Type,
        where query: MessageQuery = .all,
        limit: Int = .max
    ) async throws -> [M] {
        try await messageStore.messages(type, where: query, limit: limit)
    }

    /// Count messages matching a predicate.
    public func messageCount<M: AgentMessage>(
        _ type: M.Type,
        where query: MessageQuery = .all
    ) async throws -> Int {
        try await messageStore.messageCount(type, where: query)
    }

    /// Publish a typed message.
    public func publish<M: AgentMessage>(_ message: M) async throws {
        try await messageStore.publish(message)
    }

    /// Expire messages older than a duration.
    public func expireMessages<M: AgentMessage>(
        _ type: M.Type,
        olderThan duration: Duration
    ) async throws {
        try await messageStore.expireMessages(type, olderThan: duration)
    }

    /// Update message status.
    public func updateStatus<M: AgentMessage>(
        _ type: M.Type,
        from: MessageStatus,
        to: MessageStatus
    ) async throws {
        try await messageStore.updateStatus(type, from: from, to: to)
    }

    // MARK: - Typed Input (for Progressive execution)

    /// Get the current typed input set by the pipeline.
    public func currentInput<T: Codable & Sendable>(_ type: T.Type) async throws -> T {
        guard let value = _currentInput as? T else {
            throw AgentError.invalidConfiguration("No current input of type \(T.self)")
        }
        return value
    }

    /// Set the current input (called by the pipeline/runner).
    public func setCurrentInput(_ value: any Sendable) {
        _currentInput = value
    }

    // MARK: - Memory

    /// Retrieve memories matching tags.
    public func retrieveMemories(tags: [String], limit: Int = 5) async throws -> [RetrievedMemory] {
        guard let store = memoryStore else { return [] }
        let strategy: RetrievalStrategy = .tagAndRecency(
            recencyWeight: 0.3, relevanceWeight: 0.4, importanceWeight: 0.3
        )
        return try await store.retrieve(tags: tags, limit: limit, strategy: strategy)
    }

    /// Record an episodic memory.
    public func recordMemory(_ memory: EpisodicMemory) async throws {
        guard let store = memoryStore else { return }
        try await store.record(memory)
    }

    // MARK: - Session State

    /// Get session state of a given type.
    public func getSessionState<T: Sendable>(_ type: T.Type) -> T? {
        sessionState[String(describing: T.self)] as? T
    }

    /// Set session state for a given type.
    public func setSessionState<T: Sendable>(_ value: T) {
        sessionState[String(describing: T.self)] = value
    }

    // MARK: - Metrics

    /// Record a step's metrics.
    public func recordStep(_ step: StepMetrics) {
        metrics.steps.append(step)
    }
}
